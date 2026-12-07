workspace "Caso18_LibrosImpresos" "Sistema de Emision y Control de Vales de Alimentacion — Libros Impresos S.A." {

    !identifiers hierarchical

    model {
        // ============================================================
        // C1 - Actores y sistema externo
        // ============================================================
        funcionario = person "Funcionario" "Trabajador de Libros Impresos S.A. que consulta su turno vigente y emite o imprime vales en el Totem."
        secretaria = person "Funcionario Multi-Vale" "Personal autorizado (ej. SEC001) para emitir vales para visitas y operar entre sucursales CENTRAL y NORTE."
        cajero = person "Cajero de Casino" "Operador de caja (ej. CAJ001) que valida vales impresos, cotiza productos y liquida diferencias o saldo a favor."
        administrador = person "Administrador" "Personal autorizado (ej. ADM001) que gestiona empleados, turnos, servicios, tarifas, vales adicionales y auditoria."

        proveedorCorreo = softwareSystem "Servicio de Correo (Sandbox / SMTP)" "Destino de avisos semanales de consumo (RF14). En el entorno evaluado opera en modo sandbox." {
            tags "SistemaExterno"
        }

        // ============================================================
        // Sistema evaluado (C2 - Contenedores y C3 - Componentes)
        // ============================================================
        sistema = softwareSystem "Sistema de Vales de Alimentacion" "Caso 18 — Emision, impresion, canje, liquidacion y auditoria de vales de alimentacion (Libros Impresos S.A.)." {
            tags "SistemaEvaluado"

            frontend = container "SPA Web Responsiva" "Interfaz web (P01 Login, P02 Totem, P03 Caja, P04 Admin) servida por Nginx en :3000." "HTML5 / CSS3 / Bootstrap 5.3 / JS Modular / Nginx" {
                tags "Frontend"
            }

            apiGateway = container "API Gateway" "Unico punto de entrada backend (:8080); aplica CORS, rate limiting, verificacion JWT y propagacion de X-Correlation-ID." "ASP.NET Core 10 Minimal API" {
                tags "Gateway"

                httpEntry = component "Adaptador HTTP y Rate Limiter" "Recibe peticiones HTTP en :8080, aplica limites auth/api, cabeceras seguras y asegura X-Correlation-ID." "Program.cs / GatewayModule" {
                    tags "EntradaC3"
                }
                identityFilter = component "Filtro de Acceso JWT" "Distingue rutas publicas (/health, login, refresh, public/*) y verifica Bearer token con auth-service." "GatewayModule.Forward" {
                    tags "ControlC3"
                }
                routeDispatcher = component "Despachador de Rutas" "Resuelve servicio interno, inyecta x-internal-service-token y contexto de usuario (x-user-*), y bloquea rutas privadas como /payments/transactions/settle." "GatewayModule.Resolve" {
                    tags "AplicacionC3"
                }
                errorMapper = component "Traductor de Errores y Logger" "Traduce fallos controlados (401/403/404/503/504) con X-Correlation-ID y registra logs HTTP sanitizados sin secretos." "Program.cs Middleware" {
                    tags "ErrorC3"
                }
            }

            authService = container "Auth Service" "Autentica usuarios con PBKDF2-SHA256, emite/verifica JWT HS256, rota refresh tokens y revoca sesiones (:4001)." "ASP.NET Core 10" {
                tags "Seguridad"

                identityApi = component "API de Identidad" "Expone /auth/login, /auth/refresh, /auth/logout, /internal/verify y /internal/users." "AuthModule.cs" {
                    tags "EntradaC3"
                }
                sessionManager = component "Gestor de Sesiones JWT" "Emite access (15m) y refresh (7d) tokens firmados con HS256 y valida vigencia/revocacion." "Security.cs / JwtTokens" {
                    tags "AplicacionC3"
                }
                credentialsVerifier = component "Verificador PBKDF2-SHA256" "Verifica contrasenias (210.000 iteraciones) y compara tokens internos en tiempo constante." "Security.cs / Passwords" {
                    tags "ControlC3"
                }
                identityRepo = component "Repositorio de Identidades" "Ejecuta consultas parametrizadas sobre AUTH_SVC.USERS y AUTH_SVC.SESSIONS." "OracleStore.cs" {
                    tags "PersistenciaC3"
                }
                secretsClient = component "Lector de Secretos" "Carga JWT_SECRET e INTERNAL_TOKEN validando minimo 32 caracteres y rechazando placeholders." "Program.cs / IConfiguration" {
                    tags "IntegracionC3"
                }
            }

            secretConfig = container "Configuracion de Secretos (.env)" "Secretos locales fuera de Git (JWT_SECRET, INTERNAL_TOKEN_*, credenciales Oracle) inyectados por Docker Compose o CI." "Variables de entorno / .env" {
                tags "Seguridad"
            }

            clients = container "Clients Service" "Gestiona sucursales, perfiles de comensal, fichas de funcionarios y asignacion mensual de turnos (:4002)." "ASP.NET Core 10" {
                tags "Privado"
            }

            inventory = container "Inventory Service" "Gestiona servicios de alimentacion, ventanas horarias por turno, valorizaciones por perfil y cotizacion server-side de productos (:4003)." "ASP.NET Core 10" {
                tags "Privado"
            }

            orders = container "Orders Service" "Coordina emision de vales (<2s), reglas de horario/turno, idempotencia, vales adicionales, canjes atomicos y auditoria (:4004)." "ASP.NET Core 10" {
                tags "Privado"

                ordersApi = component "API de Vales y Canjes" "Expone /vouchers/issue, /vouchers/additional, /vouchers/{id}/print, /vouchers/{numeroVale}/redeem y /reports/audit." "OrdersModule.cs" {
                    tags "EntradaC3"
                }
                accessPolicy = component "Politica de Acceso y Propiedad" "Exige rol autorizado (FUNCIONARIO/CAJERO/ADMINISTRADOR) y valida propiedad del recurso (anti-IDOR)." "RequestContext / AuthorizeOwner" {
                    tags "ControlC3"
                }
                idempotencyAndRules = component "Reglas de Turno e Idempotencia" "Valida ventana horaria America/Santiago, limite de vales por horario y clave unica de idempotencia." "OrdersModule.WithinWindow" {
                    tags "ControlC3"
                }
                orderWorkflow = component "Orquestador de Vales y Canjes" "Coordina emision, calculo de diferencia/saldo a favor y transaccion atomica de canje en Oracle." "OrdersModule Workflow" {
                    tags "AplicacionC3"
                }
                clientsAdapter = component "Adaptador de Clients" "Consulta ficha, perfil y turno mensual vigente propagando X-Correlation-ID." "ServiceHttp.cs" {
                    tags "IntegracionC3"
                }
                inventoryAdapter = component "Adaptador de Inventory" "Consulta servicios/tarifas y solicita cotizacion server-side de productos propagando X-Correlation-ID." "ServiceHttp.cs" {
                    tags "IntegracionC3"
                }
                paymentAdapter = component "Adaptador de Payments" "Solicita liquidacion idempotente /transactions/settle antes de marcar el vale como CANJEADO." "ServiceHttp.cs" {
                    tags "IntegracionC3"
                }
                ordersRepo = component "Repositorio de Vales" "Persiste VOUCHERS, REDEMPTIONS y REDEMPTION_ITEMS en transacciones Oracle." "OracleStore.cs" {
                    tags "PersistenciaC3"
                }
            }

            payments = container "Payments Service" "Liquida canjes con clave de idempotencia, consulta transacciones y ejecuta SP PL/SQL de avisos semanales (:4005)." "ASP.NET Core 10" {
                tags "Privado"
            }

            graphqlGateway = container "GraphQL Gateway" "Agrega informacion de 4 servicios para miResumenComensal y detalleVale con limites de consulta y partialErrors (:4006)." "ASP.NET Core 10 / Hot Chocolate" {
                tags "Gateway"

                graphqlEndpoint = component "Endpoint GraphQL" "Atiende POST /graphql en red privada exigiendo x-internal-service-token y contexto de usuario." "GraphQLModule.cs" {
                    tags "EntradaC3"
                }
                queryValidator = component "Validador de Limites GraphQL" "Bloquea consultas que excedan profundidad > 4, complejidad > 500 o > 40 alias antes de resolver." "GraphQLModule Middleware" {
                    tags "ControlC3"
                }
                fieldAccess = component "Control de Contexto y Rol" "Exige usuario autenticado en RequestContext y restringe datos al titular o roles autorizados." "GraphQuery / RequestContext" {
                    tags "ControlC3"
                }
                resolvers = component "Resolvers de Negocio" "Resuelve miResumenComensal y detalleVale en paralelo conservando X-Correlation-ID." "GraphQuery.cs" {
                    tags "AplicacionC3"
                }
                serviceConnectors = component "Conectores de Subsistemas" "Invoca clients, inventory, orders y payments mediante ServiceHttp con token interno." "ServiceHttp.cs" {
                    tags "IntegracionC3"
                }
                responseComposer = component "Compositor con PartialErrors" "Captura fallos de subsistemas aislados y los reporta en partialErrors sin ocultar degradacion." "GraphQuery.Safe" {
                    tags "ErrorC3"
                }
            }

            dbAuth = container "Esquema AUTH_SVC" "Tablas USERS y SESSIONS aisladas por usuario de base de datos." "Oracle Database Free 23" {
                tags "BaseDatos"
            }
            dbClients = container "Esquema CLIENTS_SVC" "Tablas BRANCHES, PROFILES, EMPLOYEES y SHIFTS." "Oracle Database Free 23" {
                tags "BaseDatos"
            }
            dbInventory = container "Esquema INVENTORY_SVC" "Tablas FOOD_SERVICES, SERVICE_WINDOWS, VALUATIONS y PRODUCTS." "Oracle Database Free 23" {
                tags "BaseDatos"
            }
            dbOrders = container "Esquema ORDERS_SVC" "Tablas VOUCHERS, REDEMPTIONS y REDEMPTION_ITEMS." "Oracle Database Free 23" {
                tags "BaseDatos"
            }
            dbPayments = container "Esquema PAYMENTS_SVC" "Tablas PAYMENT_TRANSACTIONS, WEEKLY_NOTICES y SP_GENERAR_AVISOS_SEMANALES." "Oracle Database Free 23" {
                tags "BaseDatos"
            }
        }

        // ============================================================
        // C1 - Relaciones de contexto
        // ============================================================
        funcionario -> sistema "Consulta su turno y emite/imprime vales de alimentacion"
        secretaria -> sistema "Emite multiples vales para visitas entre sucursales"
        cajero -> sistema "Valida vales, cotiza consumo y liquida canjes en casino"
        administrador -> sistema "Administra empleados, turnos, servicios, adicionales y auditoria"
        sistema -> proveedorCorreo "Despacha avisos semanales de consumo (modo sandbox en evaluacion)" "HTTPS / Sandbox"

        // ============================================================
        // C2 - Relaciones entre actores y contenedores
        // ============================================================
        funcionario -> sistema.frontend "Usa P01 Login y P02 Totem" "Navegador web (HTTP :3000)"
        secretaria -> sistema.frontend "Emite vales de visita entre sedes en P02 Totem" "Navegador web (HTTP :3000)"
        cajero -> sistema.frontend "Canjea vales y liquida ventas en P03 Caja" "Navegador web (HTTP :3000)"
        administrador -> sistema.frontend "Gestiona catalogo, turnos, adicionales y auditoria en P04 Admin" "Navegador web (HTTP :3000)"

        sistema.frontend -> sistema.apiGateway "Envia operaciones REST y GraphQL con JWT y X-Correlation-ID" "HTTP/JSON (:8080)"
        sistema.apiGateway -> sistema.authService "Valida tokens JWT y enruta login/refresh/logout" "HTTP/JSON (private_net :4001)"
        sistema.apiGateway -> sistema.clients "Enruta consultas y administracion de fichas/turnos" "HTTP/JSON (private_net :4002)"
        sistema.apiGateway -> sistema.inventory "Enruta catalogo de servicios, tarifas y productos" "HTTP/JSON (private_net :4003)"
        sistema.apiGateway -> sistema.orders "Enruta emision, impresion, canje y auditoria de vales" "HTTP/JSON (private_net :4004)"
        sistema.apiGateway -> sistema.payments "Enruta consultas de pagos y avisos semanales" "HTTP/JSON (private_net :4005)"
        sistema.apiGateway -> sistema.graphqlGateway "Enruta consultas agregadas /api/v1/graphql" "HTTP/GraphQL (private_net :4006)"

        sistema.clients -> sistema.authService "Crea cuenta vinculada con mismo ID en alta de funcionario" "HTTP/JSON (/internal/users)"
        sistema.orders -> sistema.clients "Consulta ficha, perfil y turno vigente" "HTTP/JSON (private_net)"
        sistema.orders -> sistema.inventory "Consulta servicios/tarifas y cotiza productos server-side" "HTTP/JSON (private_net)"
        sistema.orders -> sistema.payments "Solicita liquidacion idempotente de canje (/transactions/settle)" "HTTP/JSON (private_net)"

        sistema.graphqlGateway -> sistema.clients "Consulta ficha del titular y sucursales" "HTTP/JSON (private_net)"
        sistema.graphqlGateway -> sistema.inventory "Consulta servicios activos y tarifas del perfil" "HTTP/JSON (private_net)"
        sistema.graphqlGateway -> sistema.orders "Consulta vales recientes y detalle del vale" "HTTP/JSON (private_net)"
        sistema.graphqlGateway -> sistema.payments "Consulta avisos semanales y liquidacion del vale" "HTTP/JSON (private_net)"

        sistema.apiGateway -> sistema.secretConfig "Lee INTERNAL_TOKEN_* al iniciar" "Env local"
        sistema.authService -> sistema.secretConfig "Lee JWT_SECRET e INTERNAL_TOKEN al iniciar" "Env local"
        sistema.clients -> sistema.secretConfig "Lee INTERNAL_TOKEN y cadena Oracle" "Env local"
        sistema.inventory -> sistema.secretConfig "Lee INTERNAL_TOKEN y cadena Oracle" "Env local"
        sistema.orders -> sistema.secretConfig "Lee INTERNAL_TOKEN y cadena Oracle" "Env local"
        sistema.payments -> sistema.secretConfig "Lee INTERNAL_TOKEN y configuracion de correo" "Env local"
        sistema.graphqlGateway -> sistema.secretConfig "Lee INTERNAL_TOKEN_*" "Env local"

        sistema.authService -> sistema.dbAuth "Lee y escribe usuarios y sesiones" "Oracle Net (ODP.NET :1521)"
        sistema.clients -> sistema.dbClients "Lee y escribe sucursales, perfiles, fichas y turnos" "Oracle Net (ODP.NET :1521)"
        sistema.inventory -> sistema.dbInventory "Lee y escribe servicios, horarios, tarifas y productos" "Oracle Net (ODP.NET :1521)"
        sistema.orders -> sistema.dbOrders "Lee y escribe vales, canjes e items" "Oracle Net (ODP.NET :1521)"
        sistema.payments -> sistema.dbPayments "Lee y escribe transacciones, avisos y ejecuta SP PL/SQL" "Oracle Net (ODP.NET :1521)"
        sistema.payments -> proveedorCorreo "Despacha avisos semanales (sandbox/SMTP)" "HTTP / Sandbox"

        // ============================================================
        // C3 - Relaciones internas de API Gateway
        // ============================================================
        sistema.frontend -> sistema.apiGateway.httpEntry "Envia solicitudes HTTP al gateway" "HTTP/JSON"
        sistema.apiGateway.httpEntry -> sistema.apiGateway.identityFilter "Solicita verificacion de acceso y JWT"
        sistema.apiGateway.identityFilter -> sistema.authService "Valida Bearer token en /internal/verify" "HTTP/JSON"
        sistema.apiGateway.identityFilter -> sistema.apiGateway.routeDispatcher "Autoriza ruta publica o usuario verificado"
        sistema.apiGateway.routeDispatcher -> sistema.clients "Reenvia rutas /api/v1/clients/*" "HTTP/JSON"
        sistema.apiGateway.routeDispatcher -> sistema.inventory "Reenvia rutas /api/v1/inventory/*" "HTTP/JSON"
        sistema.apiGateway.routeDispatcher -> sistema.orders "Reenvia rutas /api/v1/orders/*" "HTTP/JSON"
        sistema.apiGateway.routeDispatcher -> sistema.payments "Reenvia rutas /api/v1/payments/* (bloqueando /settle)" "HTTP/JSON"
        sistema.apiGateway.routeDispatcher -> sistema.graphqlGateway "Reenvia /api/v1/graphql" "HTTP/GraphQL"
        sistema.apiGateway.routeDispatcher -> sistema.apiGateway.errorMapper "Entrega fallos de red/timeout (503/504)"

        // ============================================================
        // C3 - Relaciones internas de GraphQL Gateway
        // ============================================================
        sistema.apiGateway -> sistema.graphqlGateway.graphqlEndpoint "Remite consulta GraphQL con contexto de usuario" "HTTP/GraphQL"
        sistema.graphqlGateway.graphqlEndpoint -> sistema.graphqlGateway.queryValidator "Evalua profundidad (<=4), complejidad (<=500) y alias (<=40)"
        sistema.graphqlGateway.queryValidator -> sistema.graphqlGateway.fieldAccess "Aprueba consulta dentro de limites"
        sistema.graphqlGateway.fieldAccess -> sistema.graphqlGateway.resolvers "Autoriza ejecucion del resolver"
        sistema.graphqlGateway.resolvers -> sistema.graphqlGateway.serviceConnectors "Ejecuta consultas paralelas con X-Correlation-ID"
        sistema.graphqlGateway.serviceConnectors -> sistema.clients "Consulta /employees/me y /public/branches" "HTTP/JSON"
        sistema.graphqlGateway.serviceConnectors -> sistema.inventory "Consulta /services activos del turno" "HTTP/JSON"
        sistema.graphqlGateway.serviceConnectors -> sistema.orders "Consulta /vouchers/my o /vouchers/{id}" "HTTP/JSON"
        sistema.graphqlGateway.serviceConnectors -> sistema.payments "Consulta /notifications/weekly o /transactions" "HTTP/JSON"
        sistema.graphqlGateway.resolvers -> sistema.graphqlGateway.responseComposer "Consolida datos y registra partialErrors si falla un servicio"

        // ============================================================
        // C3 - Relaciones internas de Auth Service
        // ============================================================
        sistema.apiGateway -> sistema.authService.identityApi "Enruta login, refresh, logout y /internal/verify" "HTTP/JSON"
        sistema.clients -> sistema.authService.identityApi "Crea usuario vinculado en /internal/users" "HTTP/JSON"
        sistema.authService.identityApi -> sistema.authService.sessionManager "Gestiona emision, verificacion y revocacion de sesiones"
        sistema.authService.sessionManager -> sistema.authService.credentialsVerifier "Verifica PBKDF2-SHA256 y hashes de refresh token"
        sistema.authService.credentialsVerifier -> sistema.authService.identityRepo "Consulta usuarios y sesiones activas"
        sistema.authService.identityRepo -> sistema.dbAuth "Ejecuta SQL parametrizado en AUTH_SVC" "ODP.NET"
        sistema.authService.sessionManager -> sistema.authService.secretsClient "Obtiene JWT_SECRET configurado"
        sistema.authService.secretsClient -> sistema.secretConfig "Lee secretos locales validados" "Env local"

        // ============================================================
        // C3 - Relaciones internas de Orders Service
        // ============================================================
        sistema.apiGateway -> sistema.orders.ordersApi "Enruta operaciones de vales y reportes" "HTTP/JSON"
        sistema.graphqlGateway -> sistema.orders.ordersApi "Consulta vales propios o detalle de vale" "HTTP/JSON"
        sistema.orders.ordersApi -> sistema.orders.accessPolicy "Comprueba rol y propiedad del recurso"
        sistema.orders.accessPolicy -> sistema.orders.idempotencyAndRules "Autoriza emision o canje"
        sistema.orders.accessPolicy -> sistema.orders.orderWorkflow "Autoriza lecturas y auditoria"
        sistema.orders.idempotencyAndRules -> sistema.orders.ordersRepo "Verifica conteo de ventana e idempotencia"
        sistema.orders.idempotencyAndRules -> sistema.orders.orderWorkflow "Aprueba operacion dentro de turno y limite"
        sistema.orders.orderWorkflow -> sistema.orders.clientsAdapter "Obtiene ficha y turno vigente"
        sistema.orders.orderWorkflow -> sistema.orders.inventoryAdapter "Obtiene servicios/tarifas o cotiza productos"
        sistema.orders.orderWorkflow -> sistema.orders.paymentAdapter "Solicita liquidacion idempotente"
        sistema.orders.orderWorkflow -> sistema.orders.ordersRepo "Persiste vale o transaccion de canje"
        sistema.orders.clientsAdapter -> sistema.clients "Invoca /employees/me o /employees" "HTTP/JSON"
        sistema.orders.inventoryAdapter -> sistema.inventory "Invoca /services o /internal/products/quote" "HTTP/JSON"
        sistema.orders.paymentAdapter -> sistema.payments "Invoca /transactions/settle" "HTTP/JSON"
        sistema.orders.ordersRepo -> sistema.dbOrders "Persiste en ORDERS_SVC" "ODP.NET"

        // ============================================================
        // Respuestas explicitas para vistas dinamicas (Paso 4)
        // ============================================================
        sistema.authService -> sistema.apiGateway "Responde validacion de identidad o rechazo 401" "HTTP/JSON"
        sistema.clients -> sistema.apiGateway "Responde ficha o rechazo 403 IDOR" "HTTP/JSON"
        sistema.clients -> sistema.orders "Devuelve ficha, perfil y turno vigente" "HTTP/JSON"
        sistema.clients -> sistema.graphqlGateway "Devuelve ficha y sucursales" "HTTP/JSON"
        sistema.inventory -> sistema.orders "Devuelve servicios/tarifas o cotizacion server-side" "HTTP/JSON"
        sistema.inventory -> sistema.graphqlGateway "Devuelve servicios activos del turno" "HTTP/JSON"
        sistema.orders -> sistema.apiGateway "Responde vale emitido/canjeado o rechazo 409/422" "HTTP/JSON"
        sistema.orders -> sistema.graphqlGateway "Devuelve vales del comensal" "HTTP/JSON"
        sistema.payments -> sistema.orders "Devuelve transaccion LIQUIDADO o error" "HTTP/JSON"
        sistema.payments -> sistema.graphqlGateway "Devuelve avisos semanales o error parcial" "HTTP/JSON"
        sistema.graphqlGateway -> sistema.apiGateway "Devuelve respuesta agregada (con o sin partialErrors)" "HTTP/GraphQL"
        sistema.apiGateway -> sistema.frontend "Entrega respuesta HTTP o error controlado con X-Correlation-ID" "HTTP/JSON"
        sistema.dbOrders -> sistema.orders "Confirma escritura/lectura en ORDERS_SVC" "ODP.NET"
        sistema.dbPayments -> sistema.payments "Confirma transaccion unica en PAYMENTS_SVC" "ODP.NET"
        sistema.frontend -> funcionario "Muestra resumen, vale imprimible o rechazo controlado" "Interfaz web"
        sistema.frontend -> cajero "Muestra error con X-Correlation-ID o canje liquidado" "Interfaz web"
        sistema.graphqlGateway.queryValidator -> sistema.graphqlGateway.graphqlEndpoint "Rechaza consulta que excede profundidad/complejidad/alias"
        sistema.graphqlGateway.graphqlEndpoint -> sistema.apiGateway "Devuelve HTTP 400 GRAPHQL_*_LIMIT_EXCEEDED" "HTTP/GraphQL"
        sistema.orders.ordersRepo -> sistema.orders.idempotencyAndRules "Informa existencia de vale previo en ventana/clave"
        sistema.orders.idempotencyAndRules -> sistema.orders.ordersApi "Rechaza duplicado con 409"
        sistema.orders.ordersApi -> sistema.apiGateway "Devuelve 409 sin crear segundo vale" "HTTP/JSON"

        // ============================================================
        // Despliegue 1: Entorno Docker Compose local (evaluado)
        // ============================================================
        dockerLocal = deploymentEnvironment "Docker_Compose_Local" {
            deploymentNode "Estacion Windows / Navegador" "Equipo local que ejecuta Chrome/Edge (o Playwright headless en pruebas)." "Windows 11 / Navegador" {
                tags "ZonaCliente"
                deploymentNode "Navegador Web (4 viewports emulados)" "Ejecuta la SPA en 375x812, 768x1024, 1024x768 y 1440x900." "Chrome / Edge" {
                    containerInstance sistema.frontend
                }
            }
            deploymentNode "Docker Desktop — Proyecto-WWW" "Orquestacion docker-compose.yml con redes public_net y private_net." "Docker Engine" {
                tags "ZonaEntorno"
                deploymentNode "Red public_net (puertos publicados)" "Unicos puntos expuestos al host: Nginx :3000 y API Gateway :8080." "Docker Bridge (public_net)" {
                    tags "ZonaPublica"
                    deploymentNode "Contenedor gateway (:8080)" "ASP.NET Core 10 (SERVICE_KIND=GATEWAY)." "mcr.microsoft.com/dotnet/aspnet:10.0" {
                        containerInstance sistema.apiGateway
                    }
                }
                deploymentNode "Red private_net (sin puertos publicados)" "Microservicios internos accesibles solo con x-internal-service-token." "Docker Bridge (private_net)" {
                    tags "ZonaPrivada"
                    deploymentNode "Contenedores privados .NET 10" "Imagen compartida libros-vales-dotnet:local (puertos 4001-4006)." "mcr.microsoft.com/dotnet/aspnet:10.0" {
                        containerInstance sistema.authService
                        containerInstance sistema.clients
                        containerInstance sistema.inventory
                        containerInstance sistema.orders
                        containerInstance sistema.payments
                        containerInstance sistema.graphqlGateway
                    }
                }
                deploymentNode "Contenedor oracle (:1521 en private_net)" "Base de datos Oracle Free 23 con 5 esquemas/usuarios separados y volumen oracle_data." "gvenzl/oracle-free:23-slim-faststart" {
                    tags "ZonaDatos"
                    containerInstance sistema.dbAuth
                    containerInstance sistema.dbClients
                    containerInstance sistema.dbInventory
                    containerInstance sistema.dbOrders
                    containerInstance sistema.dbPayments
                }
                deploymentNode "Inyeccion de configuracion local" "Archivo .env local fuera de Git cargado por Docker Compose." "Docker Compose Env" {
                    tags "ZonaSecretos"
                    containerInstance sistema.secretConfig
                }
            }
        }

        // ============================================================
        // Despliegue 2: Pipeline CI en GitHub Actions
        // ============================================================
        ciPipeline = deploymentEnvironment "GitHub_Actions_CI" {
            deploymentNode "Runner ubuntu-latest (.github/workflows/ci.yml)" "Compila .NET 10, levanta Docker Compose y ejecuta suites E1, E2 y E3." "GitHub Actions" {
                tags "ZonaLocal"
                deploymentNode "Playwright Chromium" "Ejecuta eval1-responsive, admin/workflows y RUN17/RUN18." "Node 22 + Chromium" {
                    containerInstance sistema.frontend
                }
                deploymentNode "Docker Compose en CI" "Ejecuta gateway, microservicios privados y Oracle Free 23 con credenciales efimeras de CI." "Docker Compose" {
                    containerInstance sistema.apiGateway
                    containerInstance sistema.authService
                    containerInstance sistema.clients
                    containerInstance sistema.inventory
                    containerInstance sistema.orders
                    containerInstance sistema.payments
                    containerInstance sistema.graphqlGateway
                    containerInstance sistema.dbAuth
                    containerInstance sistema.dbClients
                    containerInstance sistema.dbInventory
                    containerInstance sistema.dbOrders
                    containerInstance sistema.dbPayments
                    containerInstance sistema.secretConfig
                }
            }
        }
    }

    views {
        // C1 - Contexto
        systemContext sistema "C1_Contexto" "Contexto del Caso 18: roles del casino/empresa y dependencia externa de correo." {
            title "C1 - Contexto del Sistema de Vales de Alimentacion (Caso 18)"
            include *
            autoLayout lr
        }

        // C2 - Contenedores (completo y recortes por recorrido)
        container sistema "C2_Contenedores" "SPA, API Gateway, GraphQL Gateway, 5 microservicios privados y 5 esquemas Oracle." {
            title "C2 - Contenedores de Libros Impresos S.A."
            include *
            autoLayout lr
        }

        container sistema "C2_Totem_Emision" "Recorrido estructural del Totem: autenticacion, agregacion GraphQL y emision de vales." {
            title "C2 - Recorte Totem y Emision de Vales"
            include funcionario secretaria sistema.frontend sistema.apiGateway sistema.authService sistema.graphqlGateway sistema.clients sistema.inventory sistema.orders sistema.payments sistema.dbOrders sistema.dbClients sistema.dbInventory
            autoLayout lr
        }

        container sistema "C2_Caja_Canje" "Recorrido estructural de Caja: validacion de vale, cotizacion server-side y liquidacion." {
            title "C2 - Recorte Caja y Liquidacion"
            include cajero administrador sistema.frontend sistema.apiGateway sistema.authService sistema.orders sistema.inventory sistema.payments sistema.dbOrders sistema.dbInventory sistema.dbPayments
            autoLayout lr
        }

        // C3 - Componentes de contenedores clave
        component sistema.apiGateway "C3_API_Gateway" "Entrada HTTP, verificacion JWT, enrutamiento privado y manejo de errores." {
            title "C3 - API Gateway (:8080)"
            include *
            autoLayout lr
        }

        component sistema.graphqlGateway "C3_GraphQL" "Validacion de limites, resolvers paralelos y manejo de partialErrors." {
            title "C3 - GraphQL Gateway (:4006)"
            include *
            autoLayout lr
        }

        component sistema.authService "C3_Auth_Service" "Autenticacion PBKDF2-SHA256, sesiones JWT rotadas y validacion interna." {
            title "C3 - Auth Service (:4001)"
            include *
            autoLayout lr
        }

        component sistema.orders "C3_Orders" "Control de acceso, reglas de turno, idempotencia y transaccion de canje." {
            title "C3 - Orders Service (:4004)"
            include *
            autoLayout lr
        }

        // ============================================================
        // Vistas dinamicas de los 3 recorridos criticos (Etapa 1 y 2)
        // ============================================================
        dynamic sistema "D_R1_Lectura_GraphQL" "Recorrido Critico 1 (exito): carga de miResumenComensal agregando 4 servicios privados." {
            title "R1 - Lectura agregada en Totem via GraphQL (CA04/P04)"
            1: funcionario -> sistema.frontend "Inicia sesion (EMP002) y abre Totem"
            2: sistema.frontend -> sistema.apiGateway "POST /api/v1/graphql (miResumenComensal) con JWT y X-Correlation-ID" "HTTP/JSON"
            3: sistema.apiGateway -> sistema.authService "POST /internal/verify" "HTTP/JSON"
            4: sistema.authService -> sistema.apiGateway "Confirma sesion activa y rol FUNCIONARIO" "HTTP/JSON"
            5: sistema.apiGateway -> sistema.graphqlGateway "Enruta consulta con x-internal-service-token y x-user-*" "HTTP/GraphQL"
            6: sistema.graphqlGateway -> sistema.clients "GET /employees/me y /public/branches" "HTTP/JSON"
            6: sistema.graphqlGateway -> sistema.inventory "GET /services?activo=true&turno=2" "HTTP/JSON"
            6: sistema.graphqlGateway -> sistema.orders "GET /vouchers/my" "HTTP/JSON"
            6: sistema.graphqlGateway -> sistema.payments "GET /notifications/weekly" "HTTP/JSON"
            7: sistema.clients -> sistema.graphqlGateway "Devuelve ficha, turno y sucursales" "HTTP/JSON"
            7: sistema.inventory -> sistema.graphqlGateway "Devuelve servicios y tarifas" "HTTP/JSON"
            7: sistema.orders -> sistema.graphqlGateway "Devuelve vales recientes" "HTTP/JSON"
            7: sistema.payments -> sistema.graphqlGateway "Devuelve avisos semanales" "HTTP/JSON"
            8: sistema.graphqlGateway -> sistema.apiGateway "Compone MealSummaryGraph (partialErrors=[])" "HTTP/GraphQL"
            9: sistema.apiGateway -> sistema.frontend "Responde 200 con X-Correlation-ID" "HTTP/JSON"
            10: sistema.frontend -> funcionario "Renderiza Totem responsivo en 4 viewports"
            autoLayout lr
        }

        dynamic sistema "D_R1_Rechazo_IDOR" "Recorrido Critico 1 (negativo): funcionario intenta leer ficha ajena (403 IDOR)." {
            title "R1 - Control de autorizacion: intento IDOR (CA06/P06)"
            1: funcionario -> sistema.frontend "Intenta consultar ficha de otro empleado"
            2: sistema.frontend -> sistema.apiGateway "GET /api/v1/clients/employees/{otroId}" "HTTP/JSON"
            3: sistema.apiGateway -> sistema.authService "POST /internal/verify" "HTTP/JSON"
            4: sistema.authService -> sistema.apiGateway "Sesion valida (EMP002, rol FUNCIONARIO)" "HTTP/JSON"
            5: sistema.apiGateway -> sistema.clients "Enruta con x-user-id=EMP002" "HTTP/JSON"
            6: sistema.clients -> sistema.apiGateway "403 FORBIDDEN (no es titular ni ADMINISTRADOR)" "HTTP/JSON"
            7: sistema.apiGateway -> sistema.frontend "Propaga 403 con X-Correlation-ID sin datos ajenos" "HTTP/JSON"
            8: sistema.frontend -> funcionario "Muestra rechazo de acceso"
            autoLayout lr
        }

        dynamic sistema "D_R2_Emision_Canje" "Recorrido Critico 2 (exito): emision en Totem (<2s) y canje/liquidacion en Caja." {
            title "R2 - Emision en Totem y Canje en Caja con persistencia Oracle (CA05/CA08)"
            1: funcionario -> sistema.frontend "Emite CENA1 en Totem (EMP002)"
            2: sistema.frontend -> sistema.apiGateway "POST /api/v1/orders/vouchers/issue" "HTTP/JSON"
            3: sistema.apiGateway -> sistema.orders "Enruta emision con X-Correlation-ID" "HTTP/JSON"
            4: sistema.orders -> sistema.clients "Valida turno vigente (/employees/me)" "HTTP/JSON"
            5: sistema.clients -> sistema.orders "Confirma Turno 2 y perfil" "HTTP/JSON"
            6: sistema.orders -> sistema.inventory "Obtiene ventana horaria y valor CLP" "HTTP/JSON"
            7: sistema.inventory -> sistema.orders "Devuelve tarifa vigente" "HTTP/JSON"
            8: sistema.orders -> sistema.dbOrders "Inserta vale IMPRESO con clave idempotente" "ODP.NET"
            9: sistema.dbOrders -> sistema.orders "Confirma commit en ORDERS_SVC.VOUCHERS" "ODP.NET"
            10: sistema.orders -> sistema.apiGateway "201 Created (<2000ms)" "HTTP/JSON"
            11: sistema.apiGateway -> sistema.frontend "Entrega comprobante imprimible" "HTTP/JSON"
            12: cajero -> sistema.frontend "Escanea vale, agrega productos y confirma venta"
            13: sistema.frontend -> sistema.apiGateway "POST /api/v1/orders/vouchers/{num}/redeem" "HTTP/JSON"
            14: sistema.apiGateway -> sistema.orders "Enruta canje (rol CAJERO)" "HTTP/JSON"
            15: sistema.orders -> sistema.inventory "POST /internal/products/quote (precios server-side)" "HTTP/JSON"
            16: sistema.inventory -> sistema.orders "Devuelve totalConsumoClp" "HTTP/JSON"
            17: sistema.orders -> sistema.payments "POST /transactions/settle (clave VOUCHER:{id})" "HTTP/JSON"
            18: sistema.payments -> sistema.dbPayments "Persiste pago unico LIQUIDADO" "ODP.NET"
            19: sistema.dbPayments -> sistema.payments "Confirma transaccion" "ODP.NET"
            20: sistema.payments -> sistema.orders "Devuelve transaccion LIQUIDADO" "HTTP/JSON"
            21: sistema.orders -> sistema.dbOrders "Actualiza CANJEADO e inserta REDEMPTION + ITEMS" "ODP.NET"
            22: sistema.dbOrders -> sistema.orders "Confirma transaccion atomica" "ODP.NET"
            23: sistema.orders -> sistema.apiGateway "201 Created con resumen financiero" "HTTP/JSON"
            24: sistema.apiGateway -> sistema.frontend "Entrega confirmacion" "HTTP/JSON"
            25: sistema.frontend -> cajero "Muestra vale CANJEADO y liquidacion"
            autoLayout lr
        }

        dynamic sistema.orders "D_R2_Idempotencia_C3" "Recorrido Critico 2 (limite): rechazo 409 ante emision duplicada en la misma ventana." {
            title "R2 - Control de duplicado / idempotencia en Orders (CA06/P06)"
            1: sistema.apiGateway -> sistema.orders.ordersApi "POST /vouchers/issue repetido para CENA1" "HTTP/JSON"
            2: sistema.orders.ordersApi -> sistema.orders.accessPolicy "Valida rol FUNCIONARIO"
            3: sistema.orders.accessPolicy -> sistema.orders.idempotencyAndRules "Verifica conteo en ventana y clave"
            4: sistema.orders.idempotencyAndRules -> sistema.orders.ordersRepo "Consulta VOUCHERS del dia/turno/servicio"
            5: sistema.orders.ordersRepo -> sistema.dbOrders "SELECT COUNT(*) en ORDERS_SVC.VOUCHERS" "ODP.NET"
            6: sistema.orders.ordersRepo -> sistema.orders.idempotencyAndRules "Detecta maximo alcanzado / clave existente"
            7: sistema.orders.idempotencyAndRules -> sistema.orders.ordersApi "Lanza DomainException 409"
            8: sistema.orders.ordersApi -> sistema.apiGateway "Responde 409 sin duplicar registro" "HTTP/JSON"
            autoLayout lr
        }

        dynamic sistema "D_R3_Fallo_Recuperacion" "Recorrido Critico 3: caida de payments-service, proteccion del vale IMPRESO y recuperacion sin cobro doble." {
            title "R3 - Fallo controlado de Payments y recuperacion (CA07/P07 y CA08/P08)"
            1: cajero -> sistema.frontend "Confirma venta con payments-service detenido"
            2: sistema.frontend -> sistema.apiGateway "POST /api/v1/orders/vouchers/{num}/redeem" "HTTP/JSON"
            3: sistema.apiGateway -> sistema.orders "Enruta canje con X-Correlation-ID" "HTTP/JSON"
            4: sistema.orders -> sistema.payments "Intenta POST /transactions/settle (sin respuesta)" "HTTP/JSON"
            5: sistema.orders -> sistema.apiGateway "503/504 UPSTREAM_UNAVAILABLE (vale sigue IMPRESO)" "HTTP/JSON"
            6: sistema.apiGateway -> sistema.frontend "Entrega error controlado + X-Correlation-ID" "HTTP/JSON"
            7: sistema.frontend -> cajero "Muestra .state-error sin perder el carrito"
            8: cajero -> sistema.frontend "Reintenta confirmar tras levantar payments-service"
            9: sistema.frontend -> sistema.apiGateway "Reenvia POST /redeem con mismo carrito" "HTTP/JSON"
            10: sistema.apiGateway -> sistema.orders "Enruta reintento" "HTTP/JSON"
            11: sistema.orders -> sistema.payments "POST /transactions/settle (idempotente)" "HTTP/JSON"
            12: sistema.payments -> sistema.dbPayments "Persiste 1 transaccion LIQUIDADO" "ODP.NET"
            13: sistema.dbPayments -> sistema.payments "Confirma pago unico" "ODP.NET"
            14: sistema.payments -> sistema.orders "Devuelve pago LIQUIDADO" "HTTP/JSON"
            15: sistema.orders -> sistema.dbOrders "Marca vale CANJEADO" "ODP.NET"
            16: sistema.dbOrders -> sistema.orders "Confirma commit" "ODP.NET"
            17: sistema.orders -> sistema.apiGateway "201 Created" "HTTP/JSON"
            18: sistema.apiGateway -> sistema.frontend "Entrega canje exitoso" "HTTP/JSON"
            19: sistema.frontend -> cajero "Muestra Canje registrado y liquidado"
            autoLayout lr
        }

        dynamic sistema.graphqlGateway "D_GraphQL_Limite_C3" "Rechazo temprano de consulta GraphQL que supera profundidad > 4, complejidad > 500 o > 40 alias." {
            title "GraphQL - Rechazo por limite de recursos antes de resolvers (C3)"
            1: sistema.apiGateway -> sistema.graphqlGateway.graphqlEndpoint "Envia consulta con profundidad > 4 o > 40 alias" "HTTP/GraphQL"
            2: sistema.graphqlGateway.graphqlEndpoint -> sistema.graphqlGateway.queryValidator "Inspecciona profundidad, complejidad y alias"
            3: sistema.graphqlGateway.queryValidator -> sistema.graphqlGateway.graphqlEndpoint "Bloquea operacion (GRAPHQL_*_LIMIT_EXCEEDED)"
            4: sistema.graphqlGateway.graphqlEndpoint -> sistema.apiGateway "Devuelve HTTP 400 sin invocar servicios privados" "HTTP/GraphQL"
            autoLayout lr
        }

        // ============================================================
        // Vistas de despliegue
        // ============================================================
        deployment sistema dockerLocal "DEP_Docker_Compose_Local" "Despliegue real evaluado en Docker Desktop con redes public_net y private_net." {
            title "Despliegue — Docker Compose Local (entorno evaluado)"
            include *
            autoLayout lr
        }

        deployment sistema ciPipeline "DEP_GitHub_Actions_CI" "Ejecucion reproducible de compilacion y suites E1/E2/E3 en GitHub Actions." {
            title "Despliegue — GitHub Actions CI"
            include *
            autoLayout lr
        }

        styles {
            element "Deployment Node" {
                background #E9EFF5
                color #213F56
                stroke #8FA5B7
            }
            element "ZonaCliente" {
                background #F1F5F9
                color #173B5D
            }
            element "ZonaEntorno" {
                background #F4F6F8
                color #213F56
            }
            element "ZonaPublica" {
                background #DCEAF7
                color #173B5D
            }
            element "ZonaPrivada" {
                background #E5EEE8
                color #20513D
            }
            element "ZonaDatos" {
                background #ECEAF2
                color #463D64
            }
            element "ZonaSecretos" {
                background #EEE5E1
                color #68483C
            }
            element "ZonaLocal" {
                background #F0F3F6
                color #243F56
            }
            element "Person" {
                shape person
                background #56718A
                color #FFFFFF
            }
            element "Software System" {
                shape roundedbox
                background #0C527A
                color #FFFFFF
            }
            element "SistemaEvaluado" {
                background #173B5D
                color #FFFFFF
            }
            element "Container" {
                shape roundedbox
                background #E3ECF5
                color #173B5D
            }
            element "Frontend" {
                shape webbrowser
                background #CDE5F7
                color #153E5B
            }
            element "Gateway" {
                background #2B6289
                color #FFFFFF
            }
            element "Seguridad" {
                background #3F6171
                color #FFFFFF
            }
            element "Privado" {
                background #D5E8EF
                color #173B5D
            }
            element "BaseDatos" {
                shape cylinder
                background #E5EAF0
                color #243F56
            }
            element "SistemaExterno" {
                background #F1EDE7
                color #544633
                stroke #A89D8A
            }
            element "Component" {
                shape roundedbox
                background #EDF3F7
                color #173B5D
            }
            element "EntradaC3" {
                background #D3E9F7
                color #153F62
            }
            element "ControlC3" {
                background #DBE4EC
                color #213F56
            }
            element "AplicacionC3" {
                background #D7E9DE
                color #20533E
            }
            element "IntegracionC3" {
                background #E9E2F2
                color #4A3666
            }
            element "PersistenciaC3" {
                background #E9EBEE
                color #334454
            }
            element "ErrorC3" {
                background #F2E6DB
                color #70462C
            }
            relationship "Relationship" {
                color #60758A
                thickness 2
            }
        }
    }
}
