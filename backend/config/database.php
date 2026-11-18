<?php

class Database {

    private $host = "127.0.0.1";
    private $port = "3307";
    private $db_name = "db_alma_wearable";
    private $username = "root";
    private $password = "";

    public function connect() {

        try {

            $connection = new PDO(
                "mysql:host=" . $this->host .
                ";port=" . $this->port .
                ";dbname=" . $this->db_name .
                ";charset=utf8mb4",
                $this->username,
                $this->password
            );

            $connection->setAttribute(
                PDO::ATTR_ERRMODE,
                PDO::ERRMODE_EXCEPTION
            );

            return $connection;

        } catch (PDOException $exception) {

            error_log($exception->getMessage());
            throw new RuntimeException(
                "No fue posible conectar con la base de datos."
            );
        }
    }
}