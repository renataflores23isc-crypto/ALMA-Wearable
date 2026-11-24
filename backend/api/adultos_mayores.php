<?php

require_once __DIR__ . "/../config/database.php";
require_once __DIR__ . "/../config/auth.php";

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, PUT, PATCH, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER["REQUEST_METHOD"] === "OPTIONS") {
    http_response_code(204);
    exit;
}

function alma_correo($value) {
    if (!is_string($value)) {
        alma_responder(false, "Ingresa un correo electrónico válido.", null, 400);
    }

    $value = strtolower(trim($value));
    if (strlen($value) > 150 || !filter_var($value, FILTER_VALIDATE_EMAIL)) {
        alma_responder(false, "Ingresa un correo electrónico válido.", null, 400);
    }

    return $value;
}

function alma_fecha_nacimiento($value) {
    if ($value === null || $value === "") {
        return null;
    }

    if (!is_string($value)) {
        alma_responder(false, "La fecha de nacimiento no es válida.", null, 400);
    }

    $date = DateTime::createFromFormat("!Y-m-d", $value);
    $errors = DateTime::getLastErrors();
    if (!$date ||
        ($errors !== false &&
            ($errors["warning_count"] > 0 || $errors["error_count"] > 0)) ||
        $date->format("Y-m-d") !== $value ||
        $date > new DateTime("today")) {
        alma_responder(false, "La fecha de nacimiento no es válida.", null, 400);
    }

    return $value;
}

function alma_emitir_respuesta_sesion(PDO $connection, $idCuidador, $idAdulto, $status) {
    $profiles = alma_perfil($connection, $idCuidador, $idAdulto);
    if (count($profiles) !== 1) {
        alma_responder(false, "No se pudo recuperar el perfil registrado.", null, 500);
    }

    $token = alma_emitir_sesion($idCuidador);
    alma_responder(true, "Perfil disponible.", [
        "session_token" => $token,
        "perfil" => $profiles[0]
    ], $status);
}

try {
    $database = new Database();
    $connection = $database->connect();
    $method = $_SERVER["REQUEST_METHOD"];
    $action = $_GET["action"] ?? "";

    if ($method === "POST" && ($action === "register" || $action === "login")) {
        alma_iniciar_sesion(false);
        $data = alma_leer_json();

        if ($action === "login") {
            $email = alma_correo($data["correo"] ?? null);
            $password = $data["password"] ?? null;
            if (!is_string($password) || $password === "") {
                alma_responder(false, "Ingresa tu contraseña.", null, 400);
            }

            $statement = $connection->prepare(
                "SELECT id_cuidador, password_hash
                 FROM cuidadores
                 WHERE correo = :correo AND activo = 1
                 LIMIT 1"
            );
            $statement->execute(["correo" => $email]);
            $caregiver = $statement->fetch(PDO::FETCH_ASSOC);
            if (!$caregiver || !password_verify($password, $caregiver["password_hash"])) {
                alma_responder(false, "Correo o contraseña incorrectos.", null, 401);
            }

            $idCuidador = (int)$caregiver["id_cuidador"];
            $profiles = alma_perfil($connection, $idCuidador);
            if (!$profiles) {
                alma_responder(
                    false,
                    "La cuenta no tiene un adulto mayor activo asociado.",
                    null,
                    409
                );
            }
            alma_emitir_respuesta_sesion(
                $connection,
                $idCuidador,
                $profiles[0]["adulto_mayor"]["id_adulto"],
                200
            );
        }

        $caregiverData = $data["cuidador"] ?? null;
        $adultData = $data["adulto_mayor"] ?? null;
        if (!is_array($caregiverData) || !is_array($adultData)) {
            alma_responder(false, "Completa los datos del cuidador y del adulto mayor.", null, 400);
        }

        $caregiverName = alma_validar_nombre(
            $caregiverData["nombre_completo"] ?? null,
            "nombre del cuidador"
        );
        $caregiverPhone = alma_validar_telefono(
            $caregiverData["telefono"] ?? null,
            "cuidador",
            true
        );
        $email = alma_correo($caregiverData["correo"] ?? null);
        $password = $caregiverData["password"] ?? null;
        if (!is_string($password) ||
            strlen($password) < 8 ||
            strlen($password) > 72) {
            alma_responder(
                false,
                "La contraseña debe tener entre 8 y 72 bytes.",
                null,
                400
            );
        }

        $adultName = alma_validar_nombre(
            $adultData["nombre_completo"] ?? null,
            "nombre del adulto mayor"
        );
        $birthDate = alma_fecha_nacimiento($adultData["fecha_nacimiento"] ?? null);
        $adultPhone = alma_validar_telefono(
            $adultData["telefono"] ?? null,
            "adulto mayor",
            false
        );

        try {
            $connection->beginTransaction();

            $statement = $connection->prepare(
                "INSERT INTO cuidadores
                    (nombre_completo, correo, telefono, password_hash)
                 VALUES
                    (:nombre, :correo, :telefono, :password_hash)"
            );
            $statement->execute([
                "nombre" => $caregiverName,
                "correo" => $email,
                "telefono" => $caregiverPhone,
                "password_hash" => password_hash($password, PASSWORD_DEFAULT)
            ]);
            $idCuidador = (int)$connection->lastInsertId();

            $statement = $connection->prepare(
                "INSERT INTO adultos_mayores
                    (nombre_completo, fecha_nacimiento, telefono)
                 VALUES
                    (:nombre, :fecha_nacimiento, :telefono)"
            );
            $statement->execute([
                "nombre" => $adultName,
                "fecha_nacimiento" => $birthDate,
                "telefono" => $adultPhone
            ]);
            $idAdulto = (int)$connection->lastInsertId();

            $statement = $connection->prepare(
                "INSERT INTO cuidadores_adultos
                    (id_cuidador, id_adulto, es_contacto_principal)
                 VALUES
                    (:id_cuidador, :id_adulto, 1)"
            );
            $statement->execute([
                "id_cuidador" => $idCuidador,
                "id_adulto" => $idAdulto
            ]);

            $connection->commit();
        } catch (PDOException $exception) {
            if ($connection->inTransaction()) {
                $connection->rollBack();
            }
            if ($exception->getCode() === "23000") {
                alma_responder(
                    false,
                    "Ese correo ya tiene una cuenta. Inicia sesión o usa otro correo.",
                    null,
                    409
                );
            }
            throw $exception;
        }

        alma_emitir_respuesta_sesion(
            $connection,
            $idCuidador,
            $idAdulto,
            201
        );
    }

    $idCuidador = alma_cuidador_autenticado($connection);

    if ($method === "POST" && $action === "logout") {
        $_SESSION = [];
        session_destroy();
        alma_responder(true, "Sesión cerrada.");
    }

    if ($method === "GET") {
        $profiles = alma_perfil($connection, $idCuidador);
        if ($action === "me") {
            if (!$profiles) {
                alma_responder(false, "No hay un adulto mayor activo asociado.", null, 404);
            }
            alma_responder(true, "Perfil consultado.", $profiles[0]);
        }

        $idAdulto = $_GET["id"] ?? null;
        if ($idAdulto !== null) {
            $idAdulto = filter_var($idAdulto, FILTER_VALIDATE_INT);
            if (!$idAdulto || $idAdulto <= 0) {
                alma_responder(false, "El ID del adulto mayor no es válido.", null, 400);
            }
            $profiles = alma_perfil($connection, $idCuidador, $idAdulto);
            if (!$profiles) {
                alma_responder(false, "No se encontró un perfil asociado.", null, 404);
            }
        }

        $adults = array_map(function ($profile) {
            return $profile["adulto_mayor"];
        }, $profiles);
        alma_responder(true, "Consulta realizada.", $adults);
    }

    if ($method === "PUT") {
        $data = alma_leer_json();
        $caregiverData = $data["cuidador"] ?? null;
        $adultData = $data["adulto_mayor"] ?? null;
        if (!is_array($caregiverData) &&
            !is_array($adultData) &&
            isset($data["id_adulto"])) {
            $idAdulto = filter_var(
                $data["id_adulto"],
                FILTER_VALIDATE_INT
            );
            if (!$idAdulto || !alma_perfil($connection, $idCuidador, $idAdulto)) {
                alma_responder(false, "No se encontró un perfil asociado.", null, 404);
            }

            $adultName = alma_validar_nombre(
                $data["nombre_completo"] ?? null,
                "nombre del adulto mayor"
            );
            $birthDate = alma_fecha_nacimiento($data["fecha_nacimiento"] ?? null);
            $adultPhone = alma_validar_telefono(
                $data["telefono"] ?? null,
                "adulto mayor",
                false
            );
            $optionalFields = [];
            foreach ([
                "direccion" => 255,
                "contacto_emergencia" => 150,
                "telefono_emergencia" => 20,
                "observaciones" => 65535
            ] as $field => $maxLength) {
                $value = $data[$field] ?? null;
                if ($value !== null && !is_string($value)) {
                    alma_responder(false, "Revisa los datos del perfil.", null, 400);
                }
                if ($value !== null && alma_longitud($value) > $maxLength) {
                    alma_responder(false, "Revisa los datos del perfil.", null, 400);
                }
                $optionalFields[$field] = $value;
            }

            $statement = $connection->prepare(
                "UPDATE adultos_mayores
                 SET nombre_completo = :nombre,
                     fecha_nacimiento = :fecha_nacimiento,
                     telefono = :telefono,
                     direccion = :direccion,
                     contacto_emergencia = :contacto_emergencia,
                     telefono_emergencia = :telefono_emergencia,
                     observaciones = :observaciones
                 WHERE id_adulto = :id_adulto
                   AND activo = 1
                   AND EXISTS (
                       SELECT 1
                       FROM cuidadores_adultos ca
                       WHERE ca.id_adulto = adultos_mayores.id_adulto
                         AND ca.id_cuidador = :id_cuidador
                   )"
            );
            $statement->execute([
                "nombre" => $adultName,
                "fecha_nacimiento" => $birthDate,
                "telefono" => $adultPhone,
                "direccion" => $optionalFields["direccion"],
                "contacto_emergencia" => $optionalFields["contacto_emergencia"],
                "telefono_emergencia" => $optionalFields["telefono_emergencia"],
                "observaciones" => $optionalFields["observaciones"],
                "id_adulto" => $idAdulto,
                "id_cuidador" => $idCuidador
            ]);
            alma_responder(true, "Adulto mayor actualizado.");
        }

        if (!is_array($caregiverData) || !is_array($adultData)) {
            alma_responder(false, "Los datos del perfil no son válidos.", null, 400);
        }

        $idAdulto = filter_var(
            $adultData["id_adulto"] ?? null,
            FILTER_VALIDATE_INT
        );
        if (!$idAdulto || !alma_perfil($connection, $idCuidador, $idAdulto)) {
            alma_responder(false, "No se encontró un perfil asociado.", null, 404);
        }

        $caregiverName = alma_validar_nombre(
            $caregiverData["nombre_completo"] ?? null,
            "nombre del cuidador"
        );
        $email = alma_correo($caregiverData["correo"] ?? null);
        $caregiverPhone = alma_validar_telefono(
            $caregiverData["telefono"] ?? null,
            "cuidador",
            true
        );
        $adultName = alma_validar_nombre(
            $adultData["nombre_completo"] ?? null,
            "nombre del adulto mayor"
        );
        $birthDate = alma_fecha_nacimiento($adultData["fecha_nacimiento"] ?? null);
        $adultPhone = alma_validar_telefono(
            $adultData["telefono"] ?? null,
            "adulto mayor",
            false
        );

        $statement = $connection->prepare(
            "SELECT id_cuidador
             FROM cuidadores
             WHERE correo = :correo AND id_cuidador <> :id_cuidador
             LIMIT 1"
        );
        $statement->execute([
            "correo" => $email,
            "id_cuidador" => $idCuidador
        ]);
        if ($statement->fetchColumn()) {
            alma_responder(false, "Ese correo ya está asociado a otra cuenta.", null, 409);
        }

        try {
            $connection->beginTransaction();
            $statement = $connection->prepare(
                "UPDATE cuidadores
                 SET nombre_completo = :nombre, correo = :correo, telefono = :telefono
                 WHERE id_cuidador = :id"
            );
            $statement->execute([
                "nombre" => $caregiverName,
                "correo" => $email,
                "telefono" => $caregiverPhone,
                "id" => $idCuidador
            ]);

            $statement = $connection->prepare(
                "UPDATE adultos_mayores
                 SET nombre_completo = :nombre,
                     fecha_nacimiento = :fecha_nacimiento,
                     telefono = :telefono
                 WHERE id_adulto = :id AND activo = 1"
            );
            $statement->execute([
                "nombre" => $adultName,
                "fecha_nacimiento" => $birthDate,
                "telefono" => $adultPhone,
                "id" => $idAdulto
            ]);
            $connection->commit();
        } catch (Throwable $exception) {
            if ($connection->inTransaction()) {
                $connection->rollBack();
            }
            throw $exception;
        }

        $profiles = alma_perfil($connection, $idCuidador, $idAdulto);
        alma_responder(true, "Perfil actualizado.", $profiles[0]);
    }

    if ($method === "PATCH") {
        $data = alma_leer_json();
        $idAdulto = filter_var(
            $data["id_adulto"] ?? null,
            FILTER_VALIDATE_INT
        );
        if (!$idAdulto || !alma_perfil($connection, $idCuidador, $idAdulto)) {
            alma_responder(false, "No se encontró un perfil asociado.", null, 404);
        }

        $statement = $connection->prepare(
            "UPDATE adultos_mayores
             SET activo = 0
             WHERE id_adulto = :id AND activo = 1"
        );
        $statement->execute(["id" => $idAdulto]);
        alma_responder(true, "Perfil desactivado.");
    }

    alma_responder(false, "Método no permitido.", null, 405);
} catch (Throwable $exception) {
    error_log("ALMA adults API failure: " . get_class($exception));
    alma_responder(false, "Ocurrió un error al procesar la solicitud.", null, 500);
}
