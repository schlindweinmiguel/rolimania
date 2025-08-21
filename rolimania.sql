-- Criar o banco com o nome do app
CREATE DATABASE IF NOT EXISTS Rolimania;
USE Rolimania;

-- =========================
-- Tabela de usuários (clientes)
-- =========================
CREATE TABLE IF NOT EXISTS Usuarios (
    id_usuario INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    telefone VARCHAR(20),
    email VARCHAR(100) UNIQUE,
    cpf VARCHAR(14) UNIQUE,
    data_cadastro TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =========================
-- Tabela de carrinhos de rolimã
-- =========================
CREATE TABLE IF NOT EXISTS Carrinhos (
    id_carrinho INT AUTO_INCREMENT PRIMARY KEY,
    modelo VARCHAR(50) NOT NULL,
    cor VARCHAR(30),
    estado ENUM('disponível', 'alugado', 'manutenção') DEFAULT 'disponível',
    preco_hora DECIMAL(10,2) NOT NULL
);

-- =========================
-- Tabela de reservas (aluguel)
-- =========================
CREATE TABLE IF NOT EXISTS Reservas (
    id_reserva INT AUTO_INCREMENT PRIMARY KEY,
    id_usuario INT NOT NULL,
    id_carrinho INT NOT NULL,
    data_inicio DATETIME NOT NULL,
    data_fim DATETIME NOT NULL,
    status ENUM('ativa', 'finalizada', 'cancelada') DEFAULT 'ativa',
    FOREIGN KEY (id_usuario) REFERENCES Usuarios(id_usuario),
    FOREIGN KEY (id_carrinho) REFERENCES Carrinhos(id_carrinho)
);

-- =========================
-- Tabela de pagamentos
-- =========================
CREATE TABLE IF NOT EXISTS Pagamentos (
    id_pagamento INT AUTO_INCREMENT PRIMARY KEY,
    id_reserva INT NOT NULL,
    valor DECIMAL(10,2) NOT NULL,
    forma_pagamento ENUM('dinheiro', 'pix', 'cartao') NOT NULL,
    data_pagamento TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_reserva) REFERENCES Reservas(id_reserva)
);

-- =========================
-- Inserindo carrinhos iniciais
-- =========================
INSERT INTO Carrinhos (modelo, cor, preco_hora) VALUES
('Rolimã Clássico', 'Vermelho', 15.00),
('Rolimã Turbo', 'Azul', 20.00),
('Rolimã Reforçado', 'Preto', 25.00);

-- =========================
-- PROCEDURE: Alugar carrinho
-- =========================
DELIMITER $$

CREATE PROCEDURE AlugarCarrinho(
    IN p_id_usuario INT,
    IN p_id_carrinho INT,
    IN p_horas INT
)
BEGIN
    DECLARE v_preco DECIMAL(10,2);
    DECLARE v_inicio DATETIME;
    DECLARE v_fim DATETIME;

    -- Pegar preço por hora do carrinho
    SELECT preco_hora INTO v_preco
    FROM Carrinhos
    WHERE id_carrinho = p_id_carrinho AND estado = 'disponível';

    IF v_preco IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Carrinho não disponível para aluguel';
    END IF;

    SET v_inicio = NOW();
    SET v_fim = DATE_ADD(v_inicio, INTERVAL p_horas HOUR);

    -- Criar a reserva
    INSERT INTO Reservas (id_usuario, id_carrinho, data_inicio, data_fim, status)
    VALUES (p_id_usuario, p_id_carrinho, v_inicio, v_fim, 'ativa');

    -- Atualizar carrinho para "alugado"
    UPDATE Carrinhos
    SET estado = 'alugado'
    WHERE id_carrinho = p_id_carrinho;
END$$

-- =========================
-- PROCEDURE: Finalizar reserva
-- =========================
CREATE PROCEDURE FinalizarReserva(
    IN p_id_reserva INT,
    IN p_forma_pagamento ENUM('dinheiro','pix','cartao')
)
BEGIN
    DECLARE v_id_carrinho INT;
    DECLARE v_id_usuario INT;
    DECLARE v_valor DECIMAL(10,2);
    DECLARE v_inicio DATETIME;
    DECLARE v_fim DATETIME;
    DECLARE v_preco_hora DECIMAL(10,2);
    DECLARE v_horas INT;

    -- Buscar dados da reserva
    SELECT r.id_carrinho, r.id_usuario, r.data_inicio, r.data_fim, c.preco_hora
    INTO v_id_carrinho, v_id_usuario, v_inicio, v_fim, v_preco_hora
    FROM Reservas r
    JOIN Carrinhos c ON r.id_carrinho = c.id_carrinho
    WHERE r.id_reserva = p_id_reserva AND r.status = 'ativa';

    IF v_id_carrinho IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Reserva inválida ou já finalizada';
    END IF;

    -- Calcular horas e valor
    SET v_horas = TIMESTAMPDIFF(HOUR, v_inicio, v_fim);
    SET v_valor = v_horas * v_preco_hora;

    -- Registrar pagamento
    INSERT INTO Pagamentos (id_reserva, valor, forma_pagamento)
    VALUES (p_id_reserva, v_valor, p_forma_pagamento);

    -- Finalizar reserva
    UPDATE Reservas
    SET status = 'finalizada'
    WHERE id_reserva = p_id_reserva;

    -- Liberar carrinho
    UPDATE Carrinhos
    SET estado = 'disponível'
    WHERE id_carrinho = v_id_carrinho;
END$$

DELIMITER ;
