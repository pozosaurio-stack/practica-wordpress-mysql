# Despliegue de WordPress y MySQL mediante Docker Compose

**Fecha de ejecución:** 30 de noviembre de 2026, zona horaria America/Guayaquil.

**Tipo de práctica:** despliegue local, comunicación entre servicios y persistencia.

**Resultado:** WordPress instalado, acceso al panel de administración y conservación de datos comprobados.

## 1. Introducción

La práctica consistió en desplegar un sitio WordPress y una base de datos MySQL utilizando Docker Compose. Se definieron dos servicios en un archivo YAML, se conectaron a una misma red y se asignó un volumen persistente a cada uno. Después se completó la instalación de WordPress desde el navegador y se accedió a su panel de administración.

La comprobación fue más allá del arranque: se escribió un marcador en la base de datos y otro en el directorio de archivos de WordPress, se recrearon los dos contenedores y se verificó que ambos marcadores permanecían. Las capturas de pantalla y los archivos de evidencia de este repositorio corresponden a la ejecución local realizada.

## 2. Objetivos

### Objetivo general

Desplegar WordPress y MySQL mediante Docker Compose, estableciendo su comunicación y la persistencia de la información.

### Objetivos específicos

- Definir los dos servicios en `docker-compose.yml`.
- Configurar una base de datos y un usuario dedicado para WordPress.
- Conectar los contenedores mediante una red `bridge` compartida.
- Conservar los datos de MySQL y los archivos de WordPress en volúmenes nombrados.
- Esperar a que MySQL esté disponible antes de iniciar WordPress.
- Completar la instalación inicial y acceder al escritorio de administración.
- Verificar la respuesta HTTP y la persistencia después de recrear los contenedores.

## 3. Fundamento

Docker Compose permite describir en un archivo los servicios, redes, volúmenes y parámetros de una aplicación formada por varios contenedores. En este caso, el servicio `wordpress` ejecuta el servidor web y la aplicación PHP; `mysql` mantiene la base de datos.

La imagen oficial de WordPress recibe los parámetros de conexión mediante `WORDPRESS_DB_HOST`, `WORDPRESS_DB_NAME`, `WORDPRESS_DB_USER` y `WORDPRESS_DB_PASSWORD`. MySQL crea la base y el usuario indicados por sus variables de inicialización cuando utiliza un directorio de datos nuevo. Las variables de inicialización no sustituyen una base de datos que ya existe. Fuentes: [imagen oficial de WordPress](https://hub.docker.com/_/wordpress) e [imagen oficial de MySQL](https://hub.docker.com/_/mysql).

Estar ejecutándose no significa que una base de datos ya acepte consultas. Por ello, MySQL tiene una comprobación de salud que ejecuta `SELECT 1` con el usuario de la aplicación, y WordPress utiliza `depends_on` con `condition: service_healthy`. Así Compose espera a que esa comprobación sea satisfactoria. Fuente: [orden de inicio y comprobaciones de salud en Compose](https://docs.docker.com/compose/how-tos/startup-order/).

Los contenedores y los volúmenes tienen ciclos de vida distintos. Un volumen nombrado puede volver a montarse en un contenedor nuevo. Esta separación permite conservar datos al recrear los contenedores, siempre que se mantengan los volúmenes. En la práctica se comprobó este comportamiento tanto para MySQL como para los archivos de WordPress.

## 4. Entorno y materiales

| Componente | Versión o configuración observada |
|---|---|
| Entorno anfitrión | Windows con Docker Desktop y contenedores Linux |
| Docker Engine y cliente | 29.9.2 |
| Docker Compose | v5.6.1 |
| WordPress | 7.1.5 |
| PHP | 8.3.37 |
| MySQL | 8.4.13 |
| Imagen de WordPress | `wordpress:php8.3-apache` |
| Imagen de MySQL | `mysql:8.4` |
| Puerto del sitio | `127.0.0.1:8080` hacia el puerto 80 del contenedor |
| Base de datos / usuario | `wordpress` / `wordpress` |
| Idioma de la instalación | Español |

Las etiquetas de las imágenes pueden recibir nuevas versiones. Los identificadores de contenido utilizados en esta ejecución se registran en [imagenes.txt](evidencias/imagenes.txt). Las versiones medidas se encuentran en [versiones.txt](evidencias/versiones.txt).

Archivos principales:

- [docker-compose.yml](docker-compose.yml): servicios, red, volúmenes y comprobaciones de salud.
- [.env.example](.env.example): nombres de las variables de configuración, sin claves reales.
- [scripts/iniciar.ps1](scripts/iniciar.ps1): genera claves locales aleatorias y arranca los servicios.
- [scripts/contenido-demo.php](scripts/contenido-demo.php): crea una entrada de demostración y configura la zona horaria.
- [scripts/verificar.ps1](scripts/verificar.ps1): comprueba la aplicación y permite repetir la prueba de persistencia.

## 5. Arquitectura

```mermaid
flowchart LR
    navegador["Navegador local"] -->|"HTTP localhost:8080"| wp
    subgraph red["Red wordpress_net — bridge"]
        wp["WordPress + PHP + Apache"] -->|"mysql:3306"| db["MySQL"]
    end
    wp --- wpdata["wordpress_data · /var/www/html"]
    db --- dbdata["mysql_data · /var/lib/mysql"]
```

Dentro de la red, `mysql` es el nombre DNS del servicio de base de datos. WordPress se conecta a `mysql:3306`; usar `localhost` desde su contenedor apuntaría al propio contenedor de WordPress.

Solo se publica el puerto HTTP del sitio en la interfaz local del computador. MySQL se utiliza desde la red de Docker y no tiene un puerto publicado en Windows. Compose aplica el prefijo `practica-wordpress-mysql_` a los nombres de la red y de los volúmenes para identificar los recursos del proyecto.

## 6. Procedimiento

### 6.1. Comprobar Docker

Se inició Docker Desktop y se verificó la disponibilidad del motor y de Compose:

```powershell
docker version
docker compose version
```

### 6.2. Crear los servicios y las credenciales

En [docker-compose.yml](docker-compose.yml) se definieron los servicios `mysql` y `wordpress`. Las credenciales se leen desde `.env`. El script de inicio genera dos contraseñas independientes mediante el generador criptográfico de .NET: una para el usuario de WordPress y otra para `root` de MySQL.

El servicio MySQL recibe `MYSQL_DATABASE`, `MYSQL_USER`, `MYSQL_PASSWORD` y `MYSQL_ROOT_PASSWORD`. WordPress utiliza los mismos nombre de base, usuario y contraseña de aplicación. El usuario `root` no se usa para conectar WordPress.

El archivo `.env` se conserva únicamente en el equipo local y está excluido del repositorio. Cambiar sus contraseñas después de inicializar el volumen no modifica automáticamente las cuentas existentes en MySQL.

### 6.3. Definir la red y los volúmenes

Los dos servicios se conectaron a `wordpress_net`, de tipo `bridge`. Se configuraron estos montajes:

| Servicio | Volumen lógico | Directorio del contenedor | Información conservada |
|---|---|---|---|
| MySQL | `mysql_data` | `/var/lib/mysql` | Tablas, usuarios y datos de la base |
| WordPress | `wordpress_data` | `/var/www/html` | Archivos de la aplicación, temas, plugins y archivos subidos |

La configuración efectiva de la red y los montajes se registró en [red-volumenes.json](evidencias/red-volumenes.json).

### 6.4. Iniciar la aplicación

Para reproducir el despliegue desde una copia nueva del repositorio:

```powershell
git clone https://github.com/pozosaurio-stack/practica-wordpress-mysql.git
cd practica-wordpress-mysql
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\iniciar.ps1
```

El script conserva `.env` si ya existe, valida la configuración y ejecuta:

```powershell
docker compose config --quiet
docker compose up -d --wait --wait-timeout 240
docker compose ps
```

En Linux o macOS se puede copiar `.env.example` a `.env`, reemplazar las dos claves de ejemplo por valores propios y ejecutar esos mismos comandos de Compose.

### 6.5. Completar la instalación inicial

Se abrió `http://localhost:8080`, se seleccionó español y se completó el formulario con el título **Práctica WordPress y MySQL**, el usuario local `estudiante` y una contraseña de administración independiente de las de MySQL.

Se utilizó `estudiante@example.test` como correo de prueba del laboratorio. No es una cuenta destinada a recibir mensajes o recuperar contraseñas. Se solicitó a los motores de búsqueda que no indexaran el sitio.

![Formulario de instalación completado, con la contraseña oculta](evidencias/01-instalacion.jpg)

*Figura 1. Configuración inicial del sitio local.*

Al enviar el formulario, WordPress confirmó que la instalación había terminado:

![Confirmación de instalación de WordPress](evidencias/02-instalado.jpg)

*Figura 2. Instalación finalizada correctamente.*

### 6.6. Acceder al panel y crear contenido de prueba

Se inició sesión en `http://localhost:8080/wp-admin/` con el usuario creado y se comprobó la aparición del escritorio de administración.

![Panel de administración de WordPress en español](evidencias/03-panel-administracion.jpg)

*Figura 3. Sesión de administración iniciada correctamente.*

Después se creó una entrada titulada **WordPress y MySQL funcionando con Docker Compose** y se configuró la zona horaria `America/Guayaquil`. El contenido de demostración puede reproducirse con:

```powershell
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
Get-Content -Raw -Encoding utf8 .\scripts\contenido-demo.php | docker compose exec -T wordpress php
```

![Entrada de demostración visible en el navegador](evidencias/04-sitio-funcionando.jpg)

*Figura 4. Contenido servido por WordPress después de la prueba de persistencia.*

### 6.7. Comprobar la persistencia

Se ejecutó:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verificar.ps1 -ProbarPersistencia
```

La prueba siguió esta secuencia:

1. Comprobar que los dos servicios estaban `running` y `healthy`.
2. Consultar WordPress, contar sus tablas y resolver el nombre `mysql` desde su contenedor.
3. Guardar el mismo identificador aleatorio en la opción `practica_persistencia` de WordPress, almacenada en MySQL, y en `wp-content/uploads/prueba-persistencia.txt`.
4. Registrar los identificadores de los dos contenedores.
5. Ejecutar `docker compose up -d --force-recreate --wait --wait-timeout 240`, manteniendo los volúmenes.
6. Comprobar que ambos contenedores tenían identificadores nuevos.
7. Leer de nuevo los dos marcadores y compararlos con el valor original.
8. Verificar que la portada y el formulario de acceso respondían con HTTP 200.

Esta prueba recreó los contenedores; no se limitó a reiniciar sus procesos. Los valores antes y después, los identificadores de los contenedores y la fecha de comprobación están en [verificacion.json](evidencias/verificacion.json).

## 7. Resultados

| Requisito | Resultado observado | Evidencia |
|---|---|---|
| Archivo Compose con dos servicios | Configuración válida | [docker-compose.yml](docker-compose.yml) |
| MySQL con base y usuario para la aplicación | Conexión y consulta correctas | [verificacion.json](evidencias/verificacion.json) |
| WordPress conectado a MySQL | Instalación y tablas creadas | [Confirmación de instalación](evidencias/02-instalado.jpg) |
| Red compartida | Nombre `mysql` resuelto y ambos servicios conectados | [red-volumenes.json](evidencias/red-volumenes.json) |
| Volúmenes persistentes | Montajes en los directorios de MySQL y WordPress | [red-volumenes.json](evidencias/red-volumenes.json) |
| Servicios en ejecución | Ambos `running` y `healthy` | [estado-servicios.txt](evidencias/estado-servicios.txt) |
| Acceso al sitio | HTTP 200 en portada y formulario de acceso | [verificacion.json](evidencias/verificacion.json) |
| Administración | Sesión iniciada y escritorio visible | [Panel de administración](evidencias/03-panel-administracion.jpg) |
| Persistencia de la base | Marcador de MySQL idéntico tras recrear el contenedor | [verificacion.json](evidencias/verificacion.json) |
| Persistencia de los archivos | Archivo de WordPress idéntico tras recrear el contenedor | [verificacion.json](evidencias/verificacion.json) |

## 8. Operación posterior

Para consultar el estado o diagnosticar un problema:

```powershell
docker compose ps
docker compose logs --tail 50 mysql wordpress
```

Para detener y volver a iniciar los servicios conservando sus recursos:

```powershell
docker compose stop
docker compose start
```

`docker compose down` elimina los contenedores y la red del proyecto, pero conserva los volúmenes nombrados por defecto. Después puede ejecutarse `docker compose up -d --wait`. La opción `down -v` eliminaría también los volúmenes y sus datos; no se utilizó en esta práctica.

La contraseña del administrador quedó en `acceso-local.txt`, excluido de Git. Las credenciales no forman parte de la entrega pública. Este despliegue está pensado para uso local: no incluye dominio público, HTTPS ni envío de correo configurado.

## 9. Conclusiones

Docker Compose permitió definir y ejecutar los dos servicios de forma conjunta. La configuración de las variables de entorno hizo posible conectar WordPress con una base MySQL inicializada para la aplicación, y la red compartida permitió localizar la base mediante el nombre del servicio.

La comprobación de salud evitó iniciar WordPress antes de que MySQL aceptara consultas. La instalación en el navegador y el acceso al panel demostraron que la comunicación funcionaba.

La prueba de recreación mostró que los datos no dependían del identificador de cada contenedor: los dos identificadores cambiaron y los marcadores permanecieron tanto en la base de datos como en el archivo de WordPress. Los volúmenes permitieron esa persistencia, aunque no sustituyen una copia de seguridad.

## 10. Referencias

- Docker. [Imagen oficial de WordPress](https://hub.docker.com/_/wordpress).
- Docker y MySQL. [Imagen oficial de MySQL](https://hub.docker.com/_/mysql).
- Docker. [Control del orden de inicio y apagado en Compose](https://docs.docker.com/compose/how-tos/startup-order/).

La grabación de audio de la actividad se entrega por separado en la plataforma académica.
