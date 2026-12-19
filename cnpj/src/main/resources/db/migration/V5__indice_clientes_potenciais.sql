-- Índice parcial para acelerar consulta de clientes potenciais
-- Filtra apenas estabelecimentos ativos nos estados alvo com telefone e e-mail válidos
CREATE INDEX IF NOT EXISTS ix_estab_clientes_potenciais
    ON estabelecimento (uf, situacao_cadastral)
    INCLUDE (cnpj_basico, cnpj_ordem, cnpj_dv, nome_fantasia, ddd1, telefone1,
             correio_eletronico, cnae_fiscal_principal, cnae_fiscal_secundaria,
             data_inicio_atividade, identificador_matriz_filial)
    WHERE situacao_cadastral = '02'
      AND uf IN ('SC', 'RS', 'PR', 'SP', 'DF')
      AND ddd1 IS NOT NULL AND trim(ddd1) <> ''
      AND telefone1 IS NOT NULL AND trim(telefone1) <> ''
      AND correio_eletronico IS NOT NULL AND trim(correio_eletronico) <> '';

-- Índice para CNAE secundária (usado quando filtro de CNAE está ativo)
CREATE INDEX IF NOT EXISTS ix_estab_cnae_sec_gin_clientes
    ON estabelecimento USING gin (string_to_array(cnae_fiscal_secundaria, ','));
