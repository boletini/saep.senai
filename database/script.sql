USE sistema_estoque_eletronicos;

CREATE TABLE CATEGORIA (
    id_categoria INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL UNIQUE,
    descricao TEXT,
    data_cadastro DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_categoria_nome (nome)
);

CREATE TABLE USUARIO (
    id_usuario INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(150) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    senha VARCHAR(255) NOT NULL,
    nivel_acesso ENUM('Administrador', 'Gerente', 'Operador') DEFAULT 'Operador',
    data_cadastro DATETIME DEFAULT CURRENT_TIMESTAMP,
    status ENUM('Ativo', 'Inativo') DEFAULT 'Ativo',
    
    INDEX idx_usuario_email (email),
    INDEX idx_usuario_status (status)
);


CREATE TABLE PRODUTO (
    id_produto INT AUTO_INCREMENT PRIMARY KEY,
    id_categoria INT NOT NULL,
    codigo_produto VARCHAR(50) NOT NULL UNIQUE,
    nome VARCHAR(200) NOT NULL,
    fabricante VARCHAR(100) NOT NULL,
    preco DECIMAL(10,2) NOT NULL,
    quantidade_estoque INT DEFAULT 0,
    estoque_minimo INT DEFAULT 5,
    status ENUM('Ativo', 'Inativo', 'Descontinuado') DEFAULT 'Ativo',
    data_cadastro DATETIME DEFAULT CURRENT_TIMESTAMP,
    data_atualizacao DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_produto_categoria FOREIGN KEY (id_categoria) 
        REFERENCES CATEGORIA(id_categoria),
    CONSTRAINT chk_produto_preco CHECK (preco >= 0),
    CONSTRAINT chk_produto_quantidade CHECK (quantidade_estoque >= 0),
    CONSTRAINT chk_produto_estoque_minimo CHECK (estoque_minimo >= 0),
    
    INDEX idx_produto_categoria (id_categoria),
    INDEX idx_produto_codigo (codigo_produto),
    INDEX idx_produto_nome (nome),
    INDEX idx_produto_fabricante (fabricante),
    INDEX idx_produto_estoque (quantidade_estoque),
    INDEX idx_produto_status (status)
) ;

-- Tabela VARIACAO_PRODUTO
CREATE TABLE VARIACAO_PRODUTO (
    id_variacao INT AUTO_INCREMENT PRIMARY KEY,
    id_produto INT NOT NULL,
    cor VARCHAR(50),
    capacidade_armazenamento VARCHAR(50),
    codigo_variacao VARCHAR(50) NOT NULL UNIQUE,
    quantidade_estoque INT DEFAULT 0,
    preco_adicional DECIMAL(10,2) DEFAULT 0.00,
    data_cadastro DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_variacao_produto FOREIGN KEY (id_produto) 
        REFERENCES PRODUTO(id_produto) ON DELETE CASCADE,
    CONSTRAINT chk_variacao_quantidade CHECK (quantidade_estoque >= 0),
    CONSTRAINT chk_variacao_preco CHECK (preco_adicional >= 0),
    
    INDEX idx_variacao_produto (id_produto),
    INDEX idx_variacao_codigo (codigo_variacao),
    INDEX idx_variacao_cor (cor)
);

CREATE TABLE ESPECIFICACAO_TECNICA (
    id_especificacao INT AUTO_INCREMENT PRIMARY KEY,
    id_produto INT NOT NULL,
    tipo_especificacao VARCHAR(100) NOT NULL,
    valor_especificacao VARCHAR(200) NOT NULL,
    unidade_medida VARCHAR(20),
    data_cadastro DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_especificacao_produto FOREIGN KEY (id_produto) 
        REFERENCES PRODUTO(id_produto) ON DELETE CASCADE,
    CONSTRAINT uk_especificacao UNIQUE (id_produto, tipo_especificacao),
    
    INDEX idx_especificacao_produto (id_produto),
    INDEX idx_especificacao_tipo (tipo_especificacao)
);
CREATE TABLE MOVIMENTACAO_ESTOQUE (
    id_movimentacao INT AUTO_INCREMENT PRIMARY KEY,
    id_produto INT NOT NULL,
    id_usuario INT NOT NULL,
    tipo_movimentacao ENUM('Entrada', 'Saída', 'Ajuste', 'Devolução') NOT NULL,
    quantidade INT NOT NULL,
    observacao TEXT,
    data_movimentacao DATETIME DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_movimentacao_produto FOREIGN KEY (id_produto) 
        REFERENCES PRODUTO(id_produto),
    CONSTRAINT fk_movimentacao_usuario FOREIGN KEY (id_usuario) 
        REFERENCES USUARIO(id_usuario),
    CONSTRAINT chk_movimentacao_quantidade CHECK (quantidade > 0),
    
    INDEX idx_movimentacao_produto (id_produto),
    INDEX idx_movimentacao_usuario (id_usuario),
    INDEX idx_movimentacao_data (data_movimentacao),
    INDEX idx_movimentacao_tipo (tipo_movimentacao)
);
CREATE TABLE ALERTA_ESTOQUE (
    id_alerta INT AUTO_INCREMENT PRIMARY KEY,
    id_produto INT NOT NULL,
    tipo_alerta ENUM('Estoque Baixo', 'Estoque Zerado', 'Estoque Crítico') NOT NULL,
    mensagem TEXT NOT NULL,
    status_alerta ENUM('Novo', 'Visualizado', 'Resolvido') DEFAULT 'Novo',
    data_alerta DATETIME DEFAULT CURRENT_TIMESTAMP,
    data_visualizacao DATETIME,
    
    CONSTRAINT fk_alerta_produto FOREIGN KEY (id_produto) 
        REFERENCES PRODUTO(id_produto) ON DELETE CASCADE,
    
    INDEX idx_alerta_produto (id_produto),
    INDEX idx_alerta_status (status_alerta),
    INDEX idx_alerta_tipo (tipo_alerta),
    INDEX idx_alerta_data (data_alerta)
);
-- TRIGGERS PARA AUTOMAÇÃO
DELIMITER //
CREATE TRIGGER trg_alerta_estoque_insert
AFTER INSERT ON PRODUTO
FOR EACH ROW
BEGIN
    IF NEW.quantidade_estoque <= NEW.estoque_minimo THEN
        IF NEW.quantidade_estoque = 0 THEN
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Zerado', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque zerado!'), 
                    'Novo');
        ELSEIF NEW.quantidade_estoque <= (NEW.estoque_minimo * 0.5) THEN
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Crítico', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque crítico: ', NEW.quantidade_estoque, ' unidades.'), 
                    'Novo');
        ELSE
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Baixo', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque baixo: ', NEW.quantidade_estoque, ' unidades.'), 
                    'Novo');
        END IF;
    END IF;
END//
DELIMITER ;

-- Trigger para gerar alertas de estoque baixo após UPDATE
DELIMITER //
CREATE TRIGGER trg_alerta_estoque_update
AFTER UPDATE ON PRODUTO
FOR EACH ROW
BEGIN
    IF NEW.quantidade_estoque <= NEW.estoque_minimo AND 
       (OLD.quantidade_estoque > OLD.estoque_minimo OR OLD.quantidade_estoque != NEW.quantidade_estoque) THEN
        
        IF NEW.quantidade_estoque = 0 THEN
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Zerado', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque zerado!'), 
                    'Novo');
        ELSEIF NEW.quantidade_estoque <= (NEW.estoque_minimo * 0.5) THEN
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Crítico', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque crítico: ', NEW.quantidade_estoque, ' unidades.'), 
                    'Novo');
        ELSE
            INSERT INTO ALERTA_ESTOQUE (id_produto, tipo_alerta, mensagem, status_alerta)
            VALUES (NEW.id_produto, 'Estoque Baixo', 
                    CONCAT('Produto "', NEW.nome, '" está com estoque baixo: ', NEW.quantidade_estoque, ' unidades.'), 
                    'Novo');
        END IF;
    END IF;
END//
DELIMITER ;
-- Procedure para realizar movimentação de estoque
DELIMITER //
CREATE PROCEDURE sp_movimentar_estoque(
    IN p_id_produto INT,
    IN p_id_usuario INT,
    IN p_tipo_movimentacao ENUM('Entrada', 'Saída', 'Ajuste', 'Devolução'),
    IN p_quantidade INT,
    IN p_observacao TEXT
)
BEGIN
    DECLARE v_quantidade_atual INT;
    DECLARE v_nova_quantidade INT;
    
    -- Obter quantidade atual
    SELECT quantidade_estoque INTO v_quantidade_atual
    FROM PRODUTO
    WHERE id_produto = p_id_produto;
    
    -- Calcular nova quantidade
    IF p_tipo_movimentacao IN ('Entrada', 'Devolução') THEN
        SET v_nova_quantidade = v_quantidade_atual + p_quantidade;
    ELSE
        SET v_nova_quantidade = v_quantidade_atual - p_quantidade;
    END IF;
    
    -- Validar se há estoque suficiente para saída
    IF v_nova_quantidade < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Estoque insuficiente para realizar esta operação';
    END IF;
    
    -- Atualizar estoque do produto
    UPDATE PRODUTO
    SET quantidade_estoque = v_nova_quantidade
    WHERE id_produto = p_id_produto;
    
    -- Registrar movimentação
    INSERT INTO MOVIMENTACAO_ESTOQUE (id_produto, id_usuario, tipo_movimentacao, quantidade, observacao)
    VALUES (p_id_produto, p_id_usuario, p_tipo_movimentacao, p_quantidade, p_observacao);
    
END//
DELIMITER ;

-- Procedure para obter relatório de estoque
DELIMITER //
CREATE PROCEDURE sp_relatorio_estoque(
    IN p_id_categoria INT
)
BEGIN
    IF p_id_categoria IS NULL OR p_id_categoria = 0 THEN
        SELECT 
            p.id_produto,
            p.codigo_produto,
            p.nome,
            p.fabricante,
            c.nome AS categoria,
            p.quantidade_estoque,
            p.estoque_minimo,
            p.preco,
            (p.quantidade_estoque * p.preco) AS valor_total_estoque,
            p.status,
            CASE 
                WHEN p.quantidade_estoque = 0 THEN 'Zerado'
                WHEN p.quantidade_estoque <= p.estoque_minimo THEN 'Baixo'
                ELSE 'Normal'
            END AS situacao_estoque
        FROM PRODUTO p
        INNER JOIN CATEGORIA c ON p.id_categoria = c.id_categoria
        ORDER BY c.nome, p.nome;
    ELSE
        SELECT 
            p.id_produto,
            p.codigo_produto,
            p.nome,
            p.fabricante,
            c.nome AS categoria,
            p.quantidade_estoque,
            p.estoque_minimo,
            p.preco,
            (p.quantidade_estoque * p.preco) AS valor_total_estoque,
            p.status,
            CASE 
                WHEN p.quantidade_estoque = 0 THEN 'Zerado'
                WHEN p.quantidade_estoque <= p.estoque_minimo THEN 'Baixo'
                ELSE 'Normal'
            END AS situacao_estoque
        FROM PRODUTO p
        INNER JOIN CATEGORIA c ON p.id_categoria = c.id_categoria
        WHERE p.id_categoria = p_id_categoria
        ORDER BY p.nome;
    END IF;
END//
DELIMITER ;

-- View para produtos com estoque baixo
CREATE VIEW vw_produtos_estoque_baixo AS
SELECT 
    p.id_produto,
    p.codigo_produto,
    p.nome,
    p.fabricante,
    c.nome AS categoria,
    p.quantidade_estoque,
    p.estoque_minimo,
    p.preco,
    CASE 
        WHEN p.quantidade_estoque = 0 THEN 'Zerado'
        WHEN p.quantidade_estoque <= (p.estoque_minimo * 0.5) THEN 'Crítico'
        ELSE 'Baixo'
    END AS nivel_alerta
FROM PRODUTO p
INNER JOIN CATEGORIA c ON p.id_categoria = c.id_categoria
WHERE p.quantidade_estoque <= p.estoque_minimo
  AND p.status = 'Ativo'
ORDER BY p.quantidade_estoque ASC;

-- View para histórico de movimentações
CREATE VIEW vw_historico_movimentacoes AS
SELECT 
    m.id_movimentacao,
    m.data_movimentacao,
    p.codigo_produto,
    p.nome AS produto,
    c.nome AS categoria,
    u.nome AS usuario,
    m.tipo_movimentacao,
    m.quantidade,
    m.observacao
FROM MOVIMENTACAO_ESTOQUE m
INNER JOIN PRODUTO p ON m.id_produto = p.id_produto
INNER JOIN CATEGORIA c ON p.id_categoria = c.id_categoria
INNER JOIN USUARIO u ON m.id_usuario = u.id_usuario
ORDER BY m.data_movimentacao DESC;

-- View para valor total do estoque por categoria
CREATE VIEW vw_valor_estoque_categoria AS
SELECT 
    c.id_categoria,
    c.nome AS categoria,
    COUNT(p.id_produto) AS total_produtos,
    SUM(p.quantidade_estoque) AS total_unidades,
    SUM(p.quantidade_estoque * p.preco) AS valor_total
FROM CATEGORIA c
LEFT JOIN PRODUTO p ON c.id_categoria = p.id_categoria
WHERE p.status = 'Ativo'
GROUP BY c.id_categoria, c.nome
ORDER BY valor_total DESC;

-- Inserir categorias
INSERT INTO CATEGORIA (nome, descricao) VALUES
('Smartphones', 'Telefones celulares inteligentes de diversas marcas'),
('Tablets', 'Tablets e iPads para uso pessoal e profissional'),
('Notebooks', 'Computadores portáteis para trabalho e entretenimento'),
('Smart TVs', 'Televisores inteligentes com conexão à internet'),
('Acessórios', 'Acessórios diversos para dispositivos eletrônicos');

-- Inserir usuário administrador padrão (senha: admin123)
INSERT INTO USUARIO (nome, email, senha, nivel_acesso, status) VALUES
('Administrador', 'admin@loja.com', '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'Administrador', 'Ativo');

-- Inserir produtos de exemplo
INSERT INTO PRODUTO (id_categoria, codigo_produto, nome, fabricante, preco, quantidade_estoque, estoque_minimo) VALUES
(1, 'SMRT-001', 'iPhone 15 Pro Max', 'Apple', 8999.00, 15, 5),
(1, 'SMRT-002', 'Galaxy S24 Ultra', 'Samsung', 7499.00, 12, 5),
(1, 'SMRT-003', 'Xiaomi 14 Pro', 'Xiaomi', 4999.00, 20, 8),
(2, 'TBLT-001', 'iPad Air 11', 'Apple', 5499.00, 8, 3),
(2, 'TBLT-002', 'Galaxy Tab S9', 'Samsung', 3999.00, 10, 4),
(3, 'NTBK-001', 'MacBook Air M3', 'Apple', 9999.00, 5, 2),
(3, 'NTBK-002', 'Dell XPS 13', 'Dell', 7999.00, 7, 3),
(4, 'SMTV-001', 'Smart TV 55 OLED', 'LG', 4999.00, 6, 2),
(4, 'SMTV-002', 'Smart TV 65 QLED', 'Samsung', 5999.00, 4, 2),
(5, 'ACSS-001', 'AirPods Pro 2', 'Apple', 1999.00, 25, 10);

-- Inserir especificações técnicas de exemplo
INSERT INTO ESPECIFICACAO_TECNICA (id_produto, tipo_especificacao, valor_especificacao, unidade_medida) VALUES
-- iPhone 15 Pro Max
(1, 'Processador', 'A17 Pro', NULL),
(1, 'Memória RAM', '8', 'GB'),
(1, 'Armazenamento', '256', 'GB'),
(1, 'Tela', '6.7', 'polegadas'),
(1, 'Resolução', '2796 x 1290', 'pixels'),
(1, 'Câmera Principal', '48', 'MP'),
(1, 'Sistema Operacional', 'iOS 17', NULL),
(1, 'Bateria', '4422', 'mAh'),
(1, 'Conectividade', 'Wi-Fi 6E, Bluetooth 5.3, 5G', NULL),

-- Galaxy S24 Ultra
(2, 'Processador', 'Snapdragon 8 Gen 3', NULL),
(2, 'Memória RAM', '12', 'GB'),
(2, 'Armazenamento', '256', 'GB'),
(2, 'Tela', '6.8', 'polegadas'),
(2, 'Resolução', '3120 x 1440', 'pixels'),
(2, 'Câmera Principal', '200', 'MP'),
(2, 'Sistema Operacional', 'Android 14', NULL),
(2, 'Bateria', '5000', 'mAh'),

-- MacBook Air M3
(6, 'Processador', 'Apple M3', NULL),
(6, 'Memória RAM', '16', 'GB'),
(6, 'Armazenamento', '512', 'GB'),
(6, 'Tela', '13.6', 'polegadas'),
(6, 'Resolução', '2560 x 1664', 'pixels'),
(6, 'Sistema Operacional', 'macOS Sonoma', NULL),
(6, 'Peso', '1.24', 'kg');

-- Inserir variações de exemplo
INSERT INTO VARIACAO_PRODUTO (id_produto, cor, capacidade_armazenamento, codigo_variacao, quantidade_estoque) VALUES
(1, 'Preto Titânio', '256GB', 'SMRT-001-PT-256', 8),
(1, 'Azul Titânio', '256GB', 'SMRT-001-AZ-256', 7),
(1, 'Preto Titânio', '512GB', 'SMRT-001-PT-512', 5),
(2, 'Preto', '256GB', 'SMRT-002-PR-256', 6),
(2, 'Violeta', '256GB', 'SMRT-002-VI-256', 6);

-- ============================================================================
-- CONSULTAS DE VERIFICAÇÃO
-- ============================================================================

-- Verificar estrutura criada
SELECT 'Banco de dados criado com sucesso!' AS status;

SELECT TABLE_NAME, TABLE_ROWS 
FROM information_schema.TABLES 
WHERE TABLE_SCHEMA = 'sistema_estoque_eletronicos'
ORDER BY TABLE_NAME;