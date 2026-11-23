
<?php

require_once __DIR__ . "/../config/database.php";

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");

if ($_SERVER["REQUEST_METHOD"] === "OPTIONS") {
    http_response_code(204);
    exit;
}

try {
    $database = new Database();
    $connection = $database->connect();

    if ($_SERVER["REQUEST_METHOD"] !== "GET") {
        http_response_code(405);
        echo json_encode([
            "success" => false,
            "message" => "Método no permitido."
        ]);
        exit;
    }

    $idAdulto = filter_input(
        INPUT_GET,
        "id_adulto",
        FILTER_VALIDATE_INT
    );

    if (!$idAdulto || $idAdulto <= 0) {
        http_response_code(400);
        echo json_encode([
            "success" => false,
            "message" => "Se requiere un ID de adulto mayor válido."
        ]);
        exit;
    }

    $sql = "SELECT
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
            ORDER BY e.fecha_evento DESC";

    $statement = $connection->prepare($sql);

    $statement->execute([
        "id_adulto" => $idAdulto
    ]);

    $eventos = $statement->fetchAll(PDO::FETCH_ASSOC);

    echo json_encode([
        "success" => true,
        "total" => count($eventos),
        "data" => $eventos
    ], JSON_UNESCAPED_UNICODE);

} catch (PDOException $e) {
    error_log("Error en eventos.php: " . $e->getMessage());

    http_response_code(500);

    echo json_encode([
        "success" => false,
        "message" => "Error al consultar los eventos.",
        "debug" => $e->getMessage()
    ]);
}