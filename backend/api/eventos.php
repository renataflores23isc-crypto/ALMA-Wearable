<?php

require_once __DIR__ . "/../config/database.php";
require_once __DIR__ . "/../config/auth.php";

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization");

if ($_SERVER["REQUEST_METHOD"] === "OPTIONS") {
    http_response_code(204);
    exit;
}

try {
    if ($_SERVER["REQUEST_METHOD"] !== "GET") {
        alma_responder(false, "Método no permitido.", null, 405);
    }

    $database = new Database();
    $connection = $database->connect();
    $idCuidador = alma_cuidador_autenticado($connection);
    $idAdulto = filter_input(INPUT_GET, "id_adulto", FILTER_VALIDATE_INT);
    if (!$idAdulto || $idAdulto <= 0) {
        alma_responder(false, "Se requiere un ID de adulto mayor válido.", null, 400);
    }

    $authorization = $connection->prepare(
        "SELECT 1
         FROM cuidadores_adultos
         WHERE id_cuidador = :id_cuidador AND id_adulto = :id_adulto
         LIMIT 1"
    );
    $authorization->execute([
        "id_cuidador" => $idCuidador,
        "id_adulto" => $idAdulto
    ]);
    if (!$authorization->fetchColumn()) {
        alma_responder(false, "No se encontró un perfil asociado.", null, 404);
    }

    $statement = $connection->prepare(
        "SELECT
            e.id_evento,
            e.tipo_evento,
            e.titulo,
            e.descripcion,
            e.nivel_prioridad,
            e.estado_atencion,
            e.fecha_evento,
            e.fecha_atencion,
            e.atendido_por
         FROM eventos e
         INNER JOIN dispositivos d
            ON e.id_dispositivo = d.id_dispositivo
         WHERE d.id_adulto = :id_adulto
         ORDER BY e.fecha_evento DESC"
    );
    $statement->execute(["id_adulto" => $idAdulto]);
    $events = $statement->fetchAll(PDO::FETCH_ASSOC);

    echo json_encode([
        "success" => true,
        "total" => count($events),
        "data" => $events
    ], JSON_UNESCAPED_UNICODE);
} catch (Throwable $exception) {
    error_log("ALMA events API failure: " . get_class($exception));
    alma_responder(false, "Ocurrió un error al consultar los eventos.", null, 500);
}
