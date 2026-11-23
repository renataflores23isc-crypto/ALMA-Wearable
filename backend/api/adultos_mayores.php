
<?php

require_once __DIR__ . "/../config/database.php";

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, PUT, PATCH, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");

if ($_SERVER["REQUEST_METHOD"] === "OPTIONS") {
    http_response_code(204);
    exit;
}

function responder($success, $message, $data = null, $status = 200) {
    http_response_code($status);

    $respuesta = [
        "success" => $success,
        "message" => $message
    ];

    if ($data !== null) {
        $respuesta["data"] = $data;
    }

    echo json_encode($respuesta, JSON_UNESCAPED_UNICODE);
    exit;
}

try {
    $database = new Database();
    $connection = $database->connect();

    $method = $_SERVER["REQUEST_METHOD"];

    switch ($method) {

        // CONSULTAR
        case "GET":

            $id = $_GET["id"] ?? null;

            if ($id !== null) {
                $sql = "SELECT * FROM adultos_mayores
                        WHERE id_adulto = :id";

                $statement = $connection->prepare($sql);
                $statement->execute(["id" => $id]);

                $adulto = $statement->fetch(PDO::FETCH_ASSOC);

                if (!$adulto) {
                    responder(false, "Adulto mayor no encontrado.", null, 404);
                }

                responder(true, "Adulto mayor encontrado.", $adulto);
            }

            $sql = "SELECT * FROM adultos_mayores
                    WHERE activo = 1
                    ORDER BY id_adulto ASC";

            $statement = $connection->query($sql);
            $adultos = $statement->fetchAll(PDO::FETCH_ASSOC);

            responder(true, "Consulta realizada.", $adultos);

        // REGISTRAR
        case "POST":

            $datos = json_decode(file_get_contents("php://input"), true);

            if (!is_array($datos) ||
                empty(trim($datos["nombre_completo"] ?? ""))) {
                responder(false, "El nombre completo es obligatorio.", null, 400);
            }

            $sql = "INSERT INTO adultos_mayores
                    (nombre_completo, fecha_nacimiento, telefono,
                     direccion, contacto_emergencia,
                     telefono_emergencia, observaciones)
                    VALUES
                    (:nombre, :fecha, :telefono, :direccion,
                     :contacto, :telefono_emergencia, :observaciones)";

            $statement = $connection->prepare($sql);

            $statement->execute([
                "nombre" => trim($datos["nombre_completo"]),
                "fecha" => $datos["fecha_nacimiento"] ?: null,
                "telefono" => $datos["telefono"] ?? null,
                "direccion" => $datos["direccion"] ?? null,
                "contacto" => $datos["contacto_emergencia"] ?? null,
                "telefono_emergencia" => $datos["telefono_emergencia"] ?? null,
                "observaciones" => $datos["observaciones"] ?? null
            ]);

            $id = $connection->lastInsertId();

            responder(true, "Adulto mayor registrado.", [
                "id_adulto" => $id
            ], 201);

        // EDITAR
        case "PUT":

            $datos = json_decode(file_get_contents("php://input"), true);

            if (!is_array($datos) ||
                empty($datos["id_adulto"]) ||
                empty(trim($datos["nombre_completo"] ?? ""))) {
                responder(false, "Faltan datos obligatorios.", null, 400);
            }

            $sql = "UPDATE adultos_mayores SET
                    nombre_completo = :nombre,
                    fecha_nacimiento = :fecha,
                    telefono = :telefono,
                    direccion = :direccion,
                    contacto_emergencia = :contacto,
                    telefono_emergencia = :telefono_emergencia,
                    observaciones = :observaciones
                    WHERE id_adulto = :id AND activo = 1";

            $statement = $connection->prepare($sql);

            $statement->execute([
                "nombre" => trim($datos["nombre_completo"]),
                "fecha" => $datos["fecha_nacimiento"] ?: null,
                "telefono" => $datos["telefono"] ?? null,
                "direccion" => $datos["direccion"] ?? null,
                "contacto" => $datos["contacto_emergencia"] ?? null,
                "telefono_emergencia" => $datos["telefono_emergencia"] ?? null,
                "observaciones" => $datos["observaciones"] ?? null,
                "id" => $datos["id_adulto"]
            ]);

            if ($statement->rowCount() === 0) {
                responder(false, "No se encontró el perfil o no hubo cambios.", null, 404);
            }

            responder(true, "Adulto mayor actualizado.");

        // DESACTIVAR
        case "PATCH":

            $datos = json_decode(file_get_contents("php://input"), true);

            if (!is_array($datos) || empty($datos["id_adulto"])) {
                responder(false, "Se requiere el ID del adulto mayor.", null, 400);
            }

            $sql = "UPDATE adultos_mayores
                    SET activo = 0
                    WHERE id_adulto = :id AND activo = 1";

            $statement = $connection->prepare($sql);
            $statement->execute(["id" => $datos["id_adulto"]]);

            if ($statement->rowCount() === 0) {
                responder(false, "Perfil no encontrado o ya desactivado.", null, 404);
            }

            responder(true, "Adulto mayor desactivado.");

        default:
            responder(false, "Método no permitido.", null, 405);
    }

} catch (Throwable $exception) {

    error_log($exception->getMessage());

    responder(false, "Ocurrió un error al procesar la solicitud.", null, 500);
}
