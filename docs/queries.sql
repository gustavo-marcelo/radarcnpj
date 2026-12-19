-- Contagem de registros por tabela
SELECT 'empresa' AS tabela, count(*) AS registros FROM empresa
UNION ALL SELECT 'estabelecimento', count(*) FROM estabelecimento
UNION ALL SELECT 'simples', count(*) FROM simples
UNION ALL SELECT 'pais', count(*) FROM pais
UNION ALL SELECT 'municipio', count(*) FROM municipio
UNION ALL SELECT 'cnae', count(*) FROM cnae
UNION ALL SELECT 'natureza_juridica', count(*) FROM natureza_juridica
UNION ALL SELECT 'qualificacao', count(*) FROM qualificacao
UNION ALL SELECT 'motivo_situacao_cadastral', count(*) FROM motivo_situacao_cadastral
ORDER BY tabela;

-- Tamanho do schema public em KB (tabelas + indices + toast)
SELECT COALESCE(round(sum(pg_total_relation_size(c.oid))::numeric / 1024), 0) AS tamanho_kb
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind IN ('r', 'm', 't', 'p');

-- Empresas que possuem determinado CNAE fiscal principal
-- Informe o código substituindo :cnae (ex.: 4929902)
SELECT DISTINCT emp.cnpj_basico,
       emp.razao_social,
       emp.natureza_juridica,
       emp.porte,
       est.nome_fantasia,
       est.situacao_cadastral,
       est.municipio,
       est.uf
FROM empresa emp
JOIN estabelecimento est ON est.cnpj_basico = emp.cnpj_basico
WHERE est.cnae_fiscal_principal = ':cnae'
ORDER BY emp.razao_social;

-- Empresas que possuem determinado CNAE fiscal principal ou secundário
-- Informe o código substituindo :cnae (ex.: 4929902)
SELECT DISTINCT emp.cnpj_basico,
       emp.razao_social,
       emp.natureza_juridica,
       emp.porte,
       est.nome_fantasia,
       est.situacao_cadastral,
       est.municipio,
       est.uf
FROM empresa emp
JOIN estabelecimento est ON est.cnpj_basico = emp.cnpj_basico
WHERE est.cnae_fiscal_principal = ':cnae'
   OR ':cnae' = ANY(string_to_array(est.cnae_fiscal_secundaria, ','))
ORDER BY emp.razao_social;

-- Potenciais clientes para gestão de eventos
-- CNAE 8230001 (principal ou secundária), estados SC/RS/PR/SP/DF,
-- estabelecimentos ATIVOS, com telefone e e-mail válidos,
-- excluindo e-mails de contabilidade (contab, contador, escritorio, fiscal, etc.).
-- Ajuste a lista de termos em NOT LIKE conforme necessário.
SELECT DISTINCT
    est.cnpj_basico,
    est.cnpj_ordem,
    est.cnpj_dv,
    (est.cnpj_basico || est.cnpj_ordem || est.cnpj_dv) AS cnpj_completo,
    emp.razao_social,
    est.nome_fantasia,
    est.situacao_cadastral,
    est.uf,
    est.municipio,
    est.cnae_fiscal_principal,
    est.cnae_fiscal_secundaria,
    est.ddd1,
    est.telefone1,
    est.ddd2,
    est.telefone2,
    est.correio_eletronico
FROM estabelecimento est
JOIN empresa emp ON emp.cnpj_basico = est.cnpj_basico
WHERE est.situacao_cadastral = '02'                                   -- ATIVA
  AND est.uf IN ('SC', 'RS', 'PR', 'SP', 'DF')
  AND (
        est.cnae_fiscal_principal = '8230001'
        OR '8230001' = ANY(string_to_array(est.cnae_fiscal_secundaria, ','))
      )
  AND est.ddd1 IS NOT NULL AND trim(est.ddd1) <> ''
  AND est.telefone1 IS NOT NULL AND trim(est.telefone1) <> ''
  AND est.correio_eletronico IS NOT NULL AND trim(est.correio_eletronico) <> ''
  AND est.correio_eletronico ~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
  AND NOT (
        lower(est.correio_eletronico) LIKE '%contab%'
        OR lower(est.correio_eletronico) LIKE '%contador%'
        OR lower(est.correio_eletronico) LIKE '%contabilidade%'
        OR lower(est.correio_eletronico) LIKE '%escritorio%'
        OR lower(est.correio_eletronico) LIKE '%escritório%'
        OR lower(est.correio_eletronico) LIKE '%fiscal%'
        OR lower(est.correio_eletronico) LIKE '%contas%'
        OR lower(est.correio_eletronico) LIKE '%departamento%'
      )
ORDER BY emp.razao_social;

-- Potenciais clientes para gestão de eventos — COM PONTUAÇÃO (score)
-- Mesmos filtros acima, mas calcula um score (0 a ~130) e ordena do maior
-- para o menor, para você trabalhar primeiro as empresas com maior potencial.
-- Critérios de score:
--   Porte: Grande(05)=30, Médio(03)=20, Pequeno(01)=10, MEI/outro=5
--   Capital social: >1.000.000=25, >100.000=15, >10.000=10, <=10.000=5
--   Matriz=15, Filial=5
--   Possui CNAE secundária=10
--   Abertura >5 anos=10, 2-5 anos=5, <2 anos=0
--   UF: SP=15, DF=10, outros=5
--   Natureza jurídica: S/A=15, LTDA=10, outros=5
SELECT DISTINCT
    est.cnpj_basico,
    est.cnpj_ordem,
    est.cnpj_dv,
    (est.cnpj_basico || est.cnpj_ordem || est.cnpj_dv) AS cnpj_completo,
    emp.razao_social,
    est.nome_fantasia,
    est.uf,
    est.municipio,
    est.ddd1,
    est.telefone1,
    est.correio_eletronico,
    emp.porte,
    emp.capital_social,
    est.identificador_matriz_filial,
    est.cnae_fiscal_secundaria,
    est.data_inicio_atividade,
    emp.natureza_juridica,
    (
        CASE emp.porte
            WHEN '05' THEN 30
            WHEN '03' THEN 20
            WHEN '01' THEN 10
            ELSE 5
        END
        +
        CASE
            WHEN emp.capital_social > 1000000 THEN 25
            WHEN emp.capital_social > 100000 THEN 15
            WHEN emp.capital_social > 10000 THEN 10
            ELSE 5
        END
        +
        CASE est.identificador_matriz_filial
            WHEN '1' THEN 15
            WHEN '2' THEN 5
            ELSE 5
        END
        +
        CASE
            WHEN est.cnae_fiscal_secundaria IS NOT NULL
                 AND trim(est.cnae_fiscal_secundaria) <> '' THEN 10
            ELSE 0
        END
        +
        CASE
            WHEN est.data_inicio_atividade <= CURRENT_DATE - INTERVAL '5 years' THEN 10
            WHEN est.data_inicio_atividade <= CURRENT_DATE - INTERVAL '2 years' THEN 5
            ELSE 0
        END
        +
        CASE est.uf
            WHEN 'SP' THEN 15
            WHEN 'DF' THEN 10
            ELSE 5
        END
        +
        CASE emp.natureza_juridica
            WHEN '2058' THEN 15
            WHEN '2062' THEN 10
            ELSE 5
        END
    ) AS score
FROM estabelecimento est
JOIN empresa emp ON emp.cnpj_basico = est.cnpj_basico
WHERE est.situacao_cadastral = '02'
  AND est.uf IN ('SC', 'RS', 'PR', 'SP', 'DF')
  AND (
        est.cnae_fiscal_principal = '8230001'
        OR '8230001' = ANY(string_to_array(est.cnae_fiscal_secundaria, ','))
      )
  AND est.ddd1 IS NOT NULL AND trim(est.ddd1) <> ''
  AND est.telefone1 IS NOT NULL AND trim(est.telefone1) <> ''
  AND est.correio_eletronico IS NOT NULL AND trim(est.correio_eletronico) <> ''
  AND est.correio_eletronico ~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
  AND NOT (
        lower(est.correio_eletronico) LIKE '%contab%'
        OR lower(est.correio_eletronico) LIKE '%contador%'
        OR lower(est.correio_eletronico) LIKE '%contabilidade%'
        OR lower(est.correio_eletronico) LIKE '%escritorio%'
        OR lower(est.correio_eletronico) LIKE '%escritório%'
        OR lower(est.correio_eletronico) LIKE '%fiscal%'
        OR lower(est.correio_eletronico) LIKE '%contas%'
        OR lower(est.correio_eletronico) LIKE '%departamento%'
      )
ORDER BY score DESC, emp.razao_social;