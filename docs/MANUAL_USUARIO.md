# Manual de usuario

## 1. Cómo entrar y cuentas de prueba

Una vez levantado el sistema con `docker compose up --build -d`, abre `http://localhost:3000`.

Para probar en local puedes usar cualquiera de estas cuentas (todas tienen clave `Libros2026!`):

| Código | Rol | Para qué sirve |
| --- | --- | --- |
| `EMP001` | Funcionario | Obrero, turno 1 |
| `EMP002` | Funcionario | Administrativo, turno 2 |
| `EMP003` | Funcionario | Jefe, turno 3 (Sucursal Norte) |
| `SEC001` | Funcionario | Secretaría de Gerencia (puede sacar varios vales para visitas) |
| `CAJ001`, `CAJ002` | Cajero | Caja Central / Caja Norte |
| `ADM001` | Administrador | Panel de administración, auditoría y avisos |

En **Ingreso / Catalogo**, escribe tu código y contraseña y haz clic en **Iniciar Sesion**. Según tu rol se abrirá **Totem Vales**, **Caja Casino** o **Administracion**. Cuando termines, usa **Cerrar Sesion** para invalidar la sesión en el servidor.

## 2. Funcionario — Sacar un vale en el Tótem

1. Entra a **Totem Vales** y revisa arriba tu perfil, turno asignado para el mes y sucursal.
2. Busca el servicio que tenga la etiqueta **Activo ahora** (los horarios permitidos dependen de tu turno).
3. Haz clic en **Emitir e Imprimir Vale (<2s)** una sola vez. Cuando aparezca el comprobante con su folio, puedes usar **Imprimir Comprobante**.
4. No puedes sacar dos veces el mismo servicio en el mismo horario: el sistema lo bloquea para evitar duplicados.
5. Si tienes perfil multi-vale (como `SEC001`), puedes escribir el nombre de la visita antes de emitir. Si Administración te asignó un vale adicional, aparecerá en **Vales Adicionales Disponibles para Imprimir**.
6. Abajo puedes revisar **Mis Vales Recientes** (con su estado actual) y **Avisos Semanales**.

*Nota:* si aparece un error `422` ("Fuera de horario"), significa que ese servicio no corresponde a tu turno o no está dentro de la ventana horaria actual.

## 3. Cajero — Canjear un vale en Caja

1. Entra a **Caja Casino** y selecciona en qué casino estás atendiendo.
2. En **Validar Vale y Canjear (CU5)** escribe el código completo del vale y presiona **Buscar**. Revisa que el estado sea `IMPRESO`.
3. Agrega los productos que pidió el funcionario. Los precios finales siempre se calculan en el servidor para evitar alteraciones.
4. Revisa el resumen: cuánto cubre el vale, si queda **saldo a favor** o si el funcionario debe pagar una **diferencia** (elige efectivo o tarjeta en ese caso).
5. Presiona **Confirmar Venta y Canjear Vale (CU5)**. El vale pasará a estado `CANJEADO`.

*Si falla algún servicio al confirmar:* no entregues los productos todavía. Anota el código de error y el `CID` que aparece en pantalla, espera a que vuelva el servicio y vuelve a presionar confirmar (el carrito se mantiene y el sistema evita cobrar dos veces el mismo vale).

## 4. Administrador — Configuración y auditoría

Desde el panel de **Administracion** tienes cuatro secciones principales:
- **Auditoria y Avisos (CU6 / CU9):** muestra cuántos vales se emitieron, imprimieron, canjearon o quedaron sin usar, la rendición por casino y el botón para generar los avisos semanales (llama al procedimiento almacenado en Oracle).
- **Servicios y Tarifas:** permite crear nuevos servicios de alimentación, definir sus horarios por turno, cambiar valores por perfil y agregar o desactivar productos del casino.
- **Perfiles y Turnos:** permite crear perfiles (normales o multi-vale), dar de alta funcionarios nuevos (creando su cuenta de acceso al mismo tiempo) y cambiar su turno mensual o sucursal.
- **Vales Adicionales y Control:** permite generar vales especiales para reuniones o visitas y anular vales que no se hayan canjeado (sin borrarlos del historial).

## 5. Problemas comunes y ayuda rápida

- **Catálogo público:** antes de iniciar sesión solo se muestran los productos del casino y sucursales. Para todo lo demás es obligatorio tener sesión iniciada.
- **Identificador `CID`:** en la barra inferior aparece un `CID` (`X-Correlation-ID`) de la última operación por si necesitas revisar qué pasó en los logs.
- **Error de conexión:** revisa con `docker compose ps` que todos los contenedores estén corriendo y que `http://localhost:8080/health` responda bien.
- **Sesión expirada:** vuelve a iniciar sesión desde la pantalla de ingreso.

*(Estas cuentas y datos son solo para probar en local; en pruebas el correo queda en modo `sandbox` y no se usa impresora térmica ni lector biométrico real.)*
