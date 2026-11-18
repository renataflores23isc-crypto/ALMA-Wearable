
<?php

require_once __DIR__ . "/../config/database.php";

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET");

try {

    $database = new Database();
    $connection = $database->connect();

    $sql = "SELECT * FROM adultos_mayores ORDER BY id_adulto ASC";

    $statement = $connection->prepare($sql);
    $statement->execute();

    $adultos = $statement->fetchAll(PDO::FETCH_ASSOC);

    echo json_encode([
        "success" => true,
        "total" => count($adultos),
        "data" => $adultos
    ], JSON_UNESCAPED_UNICODE);

} catch (Throwable $exception) {

    http_response_code(500);

    echo json_encode([
        "success" => false,
        "message" => "Error al consultar adultos mayores."
    ], JSON_UNESCAPED_UNICODE);
}
