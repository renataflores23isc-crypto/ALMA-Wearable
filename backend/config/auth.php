<?php

function alma_responder($success, $message, $data = null, $status = 200) {
    http_response_code($status);
    $response = [
        "success" => $success,
        "message" => $message
    ];
    if ($data !== null) {
        $response["data"] = $data;
    }

    echo json_encode($response, JSON_UNESCAPED_UNICODE);
    exit;
}

function alma_iniciar_sesion($requerida = true) {
    if (session_status() === PHP_SESSION_ACTIVE) {
        return;
    }

    ini_set("session.use_cookies", "0");
    session_name("ALMA_SESSION");

    if ($requerida) {
        $headers = function_exists("getallheaders") ? getallheaders() : [];
        $authorization = $_SERVER["HTTP_AUTHORIZATION"] ??
            $headers["Authorization"] ??
            $headers["authorization"] ??
            "";

        if (!preg_match('/^Bearer ([A-Za-z0-9,-]{20,128})$/D', $authorization, $match)) {
            alma_responder(false, "Inicia sesión para consultar este perfil.", null, 401);
        }

        session_id($match[1]);
    }

    if (!session_start()) {
        alma_responder(false, "No se pudo iniciar la sesión.", null, 500);
    }
}

function alma_cuidador_autenticado(PDO $connection) {
    alma_iniciar_sesion(true);

    $idCuidador = filter_var(
        $_SESSION["id_cuidador"] ?? null,
        FILTER_VALIDATE_INT
    );
    $expiresAt = filter_var(
        $_SESSION["expira_en"] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$idCuidador || !$expiresAt || $expiresAt <= time()) {
        $_SESSION = [];
        session_destroy();
        alma_responder(false, "La sesión venció. Inicia sesión de nuevo.", null, 401);
    }

    $statement = $connection->prepare(
        "SELECT id_cuidador
         FROM cuidadores
         WHERE id_cuidador = :id AND activo = 1
         LIMIT 1"
    );
    $statement->execute(["id" => $idCuidador]);

    if (!$statement->fetchColumn()) {
        $_SESSION = [];
        session_destroy();
        alma_responder(false, "La cuenta no está disponible.", null, 401);
    }

    return (int)$idCuidador;
}

function alma_emitir_sesion($idCuidador) {
    if (!session_regenerate_id(true)) {
        alma_responder(false, "No se pudo iniciar la sesión.", null, 500);
    }

    $_SESSION = [
        "id_cuidador" => (int)$idCuidador,
        "expira_en" => time() + (30 * 24 * 60 * 60)
    ];
    session_write_close();

    return session_id();
}

function alma_leer_json() {
    $raw = file_get_contents("php://input");
    $data = json_decode($raw, true);

    if (!is_array($data)) {
        alma_responder(false, "La solicitud no contiene datos válidos.", null, 400);
    }

    return $data;
}

function alma_longitud($value) {
    return function_exists("mb_strlen") ? mb_strlen($value, "UTF-8") : strlen($value);
}

function alma_validar_nombre($value, $label, $maxLength = 150) {
    if (!is_string($value)) {
        alma_responder(false, "El campo $label es obligatorio.", null, 400);
    }

    $value = trim($value);
    if ($value === "" || alma_longitud($value) > $maxLength) {
        alma_responder(false, "Revisa el campo $label.", null, 400);
    }

    return $value;
}

function alma_validar_telefono($value, $label, $required) {
    if ($value === null) {
        if ($required) {
            alma_responder(false, "El teléfono de $label es obligatorio.", null, 400);
        }
        return null;
    }

    if (!is_string($value)) {
        alma_responder(false, "Revisa el teléfono de $label.", null, 400);
    }

    if (trim($value) === "") {
        if ($required) {
            alma_responder(false, "El teléfono de $label es obligatorio.", null, 400);
        }
        return null;
    }

    if (alma_longitud($value) > 20) {
        alma_responder(false, "Revisa el teléfono de $label.", null, 400);
    }

    $value = trim($value);
    $normalized = preg_replace('/[\s().-]/', '', $value);
    if (!preg_match('/^\+?\d{7,15}$/D', $normalized)) {
        alma_responder(false, "Ingresa un teléfono válido para $label.", null, 400);
    }

    return $normalized;
}

function alma_perfil(PDO $connection, $idCuidador, $idAdulto = null) {
    $sql = "SELECT
                c.id_cuidador,
                c.nombre_completo AS nombre_cuidador,
                c.correo,
                c.telefono AS telefono_cuidador,
                a.id_adulto,
                a.nombre_completo AS nombre_adulto,
                a.fecha_nacimiento,
                a.telefono AS telefono_adulto,
                a.activo
            FROM cuidadores c
            INNER JOIN cuidadores_adultos ca
                ON ca.id_cuidador = c.id_cuidador
            INNER JOIN adultos_mayores a
                ON a.id_adulto = ca.id_adulto
            WHERE c.id_cuidador = :id_cuidador
              AND a.activo = 1";
    $parameters = ["id_cuidador" => $idCuidador];

    if ($idAdulto !== null) {
        $sql .= " AND a.id_adulto = :id_adulto";
        $parameters["id_adulto"] = $idAdulto;
    }

    $sql .= " ORDER BY ca.es_contacto_principal DESC, ca.fecha_asignacion ASC";
    $statement = $connection->prepare($sql);
    $statement->execute($parameters);
    $rows = $statement->fetchAll(PDO::FETCH_ASSOC);

    return array_map(function ($row) {
        return [
            "cuidador" => [
                "id_cuidador" => (int)$row["id_cuidador"],
                "nombre_completo" => $row["nombre_cuidador"],
                "correo" => $row["correo"],
                "telefono" => $row["telefono_cuidador"]
            ],
            "adulto_mayor" => [
                "id_adulto" => (int)$row["id_adulto"],
                "nombre_completo" => $row["nombre_adulto"],
                "fecha_nacimiento" => $row["fecha_nacimiento"],
                "telefono" => $row["telefono_adulto"],
                "activo" => (bool)$row["activo"]
            ]
        ];
    }, $rows);
}
