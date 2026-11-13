
<?php

require_once __DIR__ . "/config/database.php";

header("Content-Type: application/json; charset=utf-8");

try {

    $database = new Database();
    $connection = $database->connect();

    echo json_encode([
        "success" => true,
        "message" => "Conexión con db_alma_wearable exitosa"
    ]);

} catch (Throwable $exception) {

    http_response_code(500);

    echo json_encode([
        "success" => false,
        "message" => $exception->getMessage()
    ]);
}
