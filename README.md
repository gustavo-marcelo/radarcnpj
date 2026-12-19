# Radar CNPJ

Consulta e análise de dados públicos do Cadastro Nacional da Pessoa Jurídica (CNPJ), baseados nos arquivos de **[Dados Abertos da Receita Federal](https://www.gov.br/receitafederal/dados/cnpj-metadados.pdf)**.

Aplicação completa em monorepo: **API REST** (Spring Boot + PostgreSQL) e **frontend** (Angular + Tailwind CSS), com segurança via JWT, importação sob demanda dos arquivos da Receita e exportação de consultas para **XLSX**.

## Stack

| Camada | Tecnologia |
| --- | --- |
| Backend | Java 25, Spring Boot 4.2.1, Spring Security (JWT), Spring JDBC, Flyway, OpenAPI (springdoc) |
| Banco de dados | PostgreSQL (dados de produção: ~70M empresas, ~68M estabelecimentos) |
| Exportação | Apache POI 5.5.1 (`poi-ooxml`) |
| Frontend | Angular 22, Tailwind CSS v4, TypeScript, RxJS |
| Qualidade | JUnit 5 (integração), Jasmine + Karma, ESLint, Prettier, Commitlint, Husky |

## Estrutura do repositório

```
├── cnpj/            # API REST (backend)
│   └── src/
│       ├── main/java/ia/espalha/cnpj/
│       │   ├── auth/          # autenticação e JWT
│       │   ├── consulta/      # consultas (empresas, estabelecimentos, domínios) e exportação XLSX
│       │   ├── importacao/    # importação dos arquivos da Receita Federal
│       │   ├── usuario/       # gestão de usuários
│       │   ├── config/        # segurança e OpenAPI
│       │   └── resources/db/migration/   # migrações Flyway (schema + índices)
│   ├── frontend/   # SPA Angular (interface web)
│   ├── dados/      # arquivos .zip da Receita Federal (gitignored)
│   └── docs/       # diretrizes de projeto e metadados
```

## Funcionalidades

### Backend (`/api`)

| Módulo | Endpoints | Descrição |
| --- | --- | --- |
| Autenticação | `POST /api/auth/login`, `POST /api/auth/registrar`, `GET /api/auth/me` | Login JWT, cadastro público (opcional) e dados do usuário autenticado |
| Empresas | `GET /api/empresas`, `GET /api/empresas/{cnpjBasico}` | Lista paginada (filtros: razão social, CNPJ básico, natureza jurídica) e detalhe |
| Estabelecimentos | `GET /api/estabelecimentos`, `GET /api/estabelecimentos/{cnpjBasico}/{ordem}/{dv}` | Lista paginada (filtros: razão social, nome fantasia, CNPJ, UF, município, CNAE, situação, matriz/filial) e detalhe |
| Domínios | `GET /api/dominios/{cnaes,municipios,naturezas,paises,qualificacoes,motivos}` | Tabelas de referência usadas em listas e filtros |
| Exportação | `GET /api/exportacao/empresas`, `GET /api/exportacao/estabelecimentos`, `GET /api/exportacao/cnaes` | Gera **XLSX** em streaming (arquivo temporário + `Content-Length`) respeitando os filtros e o parâmetro `limite` |
| Importação | `GET /api/importacao/status`, `POST /api/importacao/iniciar`, `POST /api/importacao/cancelar` | Importação (re)importada dos arquivos da Receita |
| Configuração | `GET/PUT /api/config/importacao` | Diretório de dados, threads e política de truncamento |

Documentação interativa em `/swagger-ui.html` (OpenAPI em `/v3/api-docs`).

### Frontend (SPA)

Telas: **Login** e **Cadastro**, **Empresas** (lista + detalhe), **Estabelecimentos** (lista + detalhe), **Consulta CNAE** (com atalho para os estabelecimentos do código) e telas de **administração** (importação e usuários, acesso `ADMIN`). Qualquer consulta listada pode ser exportada para **XLSX** com limite definido pelo usuário.

## Como executar

### Docker Compose (recomendado)

Com **apenas o Docker instalado**, suba tudo (banco + API + frontend):

```bash
cd docker
cp .env.example .env   # opcional — ajuste segredos/admin/CORS
docker compose up -d --build
```

- Frontend: http://localhost:4200
- API: http://localhost:8080 (Swagger em http://localhost:8080/swagger-ui.html)
- Admin padrão: `admin@exemplo.com` / `admin123`

Observações:

- Tudo o que é Docker (compose, Dockerfiles, nginx, `.env`) vive em `docker/`.
- Os Dockerfiles **não compilam do código**: baixam o **último Release** do GitHub
  (`releases/latest`) — o jar da API e o zip do SPA. Em fork, ajuste `GITHUB_REPO` no `.env`.
  **Atenção:** é preciso existir ao menos um Release antes do `--build`.
- Cole os arquivos `.zip` da Receita em `dados/` (na raiz, montado em `/dados` no contêiner da API) e
  dispare a importação pela tela de administração ou com `APP_IMPORT_ENABLED=true`.
- Os dados ficam em um volume Docker (`cnpj-db-data`); ele só é criado na primeira execução.
- Logs: `docker compose logs -f api`.

### Releases (GitHub)

Os artefatos publicados em um Release são consumidos pelo Docker:

- `cnpj.jar` — API Spring Boot (backend)
- `radar-cnpj-frontend.zip` — SPA Angular (frontend, `apiBaseUrl=/api`)

Dois jeitos de criar um Release (workflow `Release` em `.github/workflows/release.yml`):

```bash
# 1) Automação via tag
git tag v0.1.0       # ou a versão que desejar
git push origin v0.1.0
```

ou

```text
2) GitHub → Actions → Release → "Run workflow" (preencha a versão, sem o "v").
```

O workflow gera as notas do release e publica os dois assets.

### Pré-requisitos (execução manual)

- [JDK 25](https://openjdk.org/projects/jdk/25/) (o backend usa o **Maven Wrapper** incluso — sem instalação de Maven)
- [Node.js 20+](https://nodejs.org/) e Angular CLI
- [PostgreSQL](https://www.postgresql.org/)

### 1. Banco de dados

```sql
CREATE USER cnpj WITH PASSWORD 'cnpj';
CREATE DATABASE cnpj OWNER cnpj;
```

O schema e os índices são criados pela **Flyway** (`baseline-on-migrate`, ideal para bases já populadas).

### 2. Backend — Configuração (`cnpj/src/main/resources/application.properties`)

O arquivo de configuração principal. Todas as propriedades podem ser sobrescritas por **variáveis de ambiente** (Spring relaxed binding: `spring.datasource.url` → `SPRING_DATASOURCE_URL`).

```properties
# application.properties (exemplo completo)
spring.application.name=cnpj

# Banco de dados
spring.datasource.url=jdbc:postgresql://localhost:5432/cnpj?currentSchema=public
spring.datasource.username=cnpj
spring.datasource.password=cnpj

spring.lifecycle.timeout-per-shutdown-phase=30s

# Flyway — baseline-on-migrate evita erro em base já populada
spring.flyway.baseline-on-migrate=true
spring.flyway.baseline-version=0
spring.flyway.schemas=public
spring.flyway.default-schema=public

# Importação (fallback quando a tabela configuracao_importacao não tem registro)
app.dados.dir=../dados
app.import.enabled=false
app.import.truncate-before=true
app.import.database=cnpj
app.import.threads=4

# Autenticação / Segurança
app.cadastro-publico=false
app.admin.email=admin@exemplo.com
app.admin.senha=admin123
app.jwt.secret=cnpj-gerencie-a-mudanca-deste-segredo-em-variavel-de-ambiente-2026-chave-256-bits-minima
app.jwt.expiration-seconds=86400

# CORS (origens permitidas, separadas por vírgula)
app.cors.origens=https://front-dev.espalha.ai,http://localhost:4200,http://127.0.0.1:4200

# Documentação OpenAPI / Swagger
springdoc.api-docs.path=/v3/api-docs
springdoc.swagger-ui.path=/swagger-ui.html

# Actuator
management.endpoint.health.show-details=never
management.endpoints.web.exposure.include=health,info
```

**Variáveis de ambiente recomendadas para produção (defina no `.env` do Docker ou no sistema):**

| Propriedade | Variável de ambiente | Descrição |
| --- | --- | --- |
| `spring.datasource.url` | `SPRING_DATASOURCE_URL` | JDBC URL do PostgreSQL |
| `spring.datasource.username` | `SPRING_DATASOURCE_USERNAME` | Usuário do banco |
| `spring.datasource.password` | `SPRING_DATASOURCE_PASSWORD` | Senha do banco |
| `app.jwt.secret` | `APP_JWT_SECRET` | **Obrigatório em produção** — chave HMAC ≥ 256 bits (32 chars) |
| `app.jwt.expiration-seconds` | `APP_JWT_EXPIRATION_SECONDS` | Expiração do access token (padrão 86400 = 24h) |
| `app.cors.origens` | `APP_CORS_ORIGENS` | Origens CORS permitidas (CSV) |
| `app.admin.email` | `APP_ADMIN_EMAIL` | E-mail do admin inicial |
| `app.admin.senha` | `APP_ADMIN_SENHA` | Senha do admin inicial (o seeder atualiza se mudar) |
| `app.cadastro-publico` | `APP_CADASTRO_PUBLICO` | Permite `POST /api/auth/registrar` público |
| `app.dados.dir` | `APP_DADOS_DIR` | Diretório dos `.zip` da Receita Federal |
| `app.import.enabled` | `APP_IMPORT_ENABLED` | Importa no boot (`true`/`false`) |

```bash
cd cnpj
export JAVA_HOME=/usr/lib/jvm/java-25-openjdk-amd64  # ou seu JDK 25
./mvnw -B clean spring-boot:run
```

A aplicação sobe em `http://localhost:8080`. Usuário administrador padrão em desenvolvimento: `admin@exemplo.com` / `admin123`.

**Testes de integração (precisa do PostgreSQL rodando):**
```bash
./mvnw -B clean test    # roda via Testcontainers ou banco local
```

### 3. Frontend — Configuração (`frontend/src/environments/environment.ts`)

Dois arquivos de ambiente:

```typescript
// frontend/src/environments/environment.ts      (desenvolvimento)
export const environment = {
  production: false,
  apiBaseUrl: 'http://localhost:8080/api',
};

// frontend/src/environments/environment.prod.ts (produção)
export const environment = {
  production: true,
  apiBaseUrl: 'https://api.exemplo.com/api',  // ajuste para seu domínio
};
```

- `ng serve` usa `environment.ts`.
- `ng build --configuration production` usa `environment.prod.ts`.
- Em dev, o proxy (`proxy.conf.json`) redireciona `/api/**` para `http://localhost:8080`, evitando CORS.

```bash
cd frontend
npm install
npm start               # http://localhost:4200 (proxy ativo)
npm run build          # build de produção (dist/frontend)
npm run lint
npm run test:ci
```

**Docker:** o build de produção injeta `environment.prod.ts` e o nginx serve o SPA; as chamadas `/api/**` vão para o container `api` (rede interna do compose).

### 4. Dados da Receita Federal (importação)

Baixe os arquivos de [dados abertos do CNPJ](https://dados-abertos-rf-cnpj.casadosdados.com.br/) e coloque os `.zip` em `dados/` (padrão, configurável). A importação pode ser feita pela tela de administração ou habilitando `APP_IMPORT_ENABLED=true` para executar no boot — com suporte a múltiplas threads e carregamento por streaming (sem estourar memória em bases com dezenas de milhões de registros).

*Nota: cada arquivo Compressed=N gera múltiplos volumes (`Empresas0.zip`, `Empresas1.zip`, ...) que são processados um a um — extração para diretório temporário, importação e limpeza automática.*

## Consultas

- Empresas e estabelecimentos são pesquisáveis por termos parciais (`ILIKE`) apoiados por índices `pg_trgm`.
- A descrição de domínios (município, natureza jurídica, etc.) é resolvida **no momento da consulta**, via joins/lookup em lote, e exibida junto ao código (ex.: `6493 — IBITINGA/SP`).
- A busca por CNAE secundária usa índice `GIN` sobre o array de códigos.

## Convenções de desenvolvimento

- **Commits**: Conventional Commits (Commitlint) + Husky + lint-staged.
- **Frontend**: ESLint (angular-eslint), Prettier, componentes standalone com `@if`/`@for` e `ChangeDetectionStrategy.OnPush`.
- **Backend**: testes de integração com execução em porta aleatória (`@SpringBootTest(webEnvironment = RANDOM_PORT)`).

## Roadmap

- [ ] CI/CD (GitHub Actions: testes e lint em todo push)
- [x] Release automatizado (workflow publica jar + SPA no GitHub; Docker baixa o último release)
- [ ] Autenticação por refresh token
- [ ] Exportação assíncrona com tarefa em segundo plano e download posterior
- [x] Docker Compose (postgres + api + frontend)
- [ ] Página pública de exemplos de API

## Licença

A definir. Este projeto consome dados públicos do **Receita Federal do Brasil** — consulte os [metadados e termos de uso](https://www.gov.br/receitafederal/dados/cnpj-metadados.pdf).

## Me pague um café

Gostou do projeto e quer apoiar? Um cafezinho é muito bem-vindo! ☕

Minha chave PIX:

```
46f6223e-682a-4898-be28-3cbb42d80d6f
```

Obrigado por usar o **Radar CNPJ**!