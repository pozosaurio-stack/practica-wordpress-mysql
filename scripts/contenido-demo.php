<?php
// Ejecutar por entrada estandar dentro del contenedor wordpress, tras instalarlo.
require '/var/www/html/wp-load.php';
if (!is_blog_installed()) {
    fwrite(STDERR, "Primero completa la instalacion de WordPress.\n");
    exit(1);
}
update_option('timezone_string', 'America/Guayaquil');
update_option('blogdescription', 'Servicios conectados y datos persistentes con Docker Compose.');
$existing = get_page_by_path('wordpress-mysql-docker-compose', OBJECT, 'post');
$id = wp_insert_post([
    'ID' => $existing ? $existing->ID : 0,
    'post_title' => 'WordPress y MySQL funcionando con Docker Compose',
    'post_name' => 'wordpress-mysql-docker-compose',
    'post_type' => 'post',
    'post_status' => 'publish',
    'post_author' => 1,
    'comment_status' => 'closed',
    'post_content' => '<!-- wp:paragraph --><p>Este sitio funciona con dos servicios definidos en docker-compose.yml: WordPress y MySQL.</p><!-- /wp:paragraph -->'
        . '<!-- wp:heading --><h2 class="wp-block-heading">Servicios conectados</h2><!-- /wp:heading -->'
        . '<!-- wp:paragraph --><p>WordPress se conecta a mysql:3306 mediante una red bridge compartida. La base de datos utiliza un usuario dedicado.</p><!-- /wp:paragraph -->'
        . '<!-- wp:heading --><h2 class="wp-block-heading">Almacenamiento persistente</h2><!-- /wp:heading -->'
        . '<!-- wp:paragraph --><p>El volumen mysql_data conserva la base de datos y wordpress_data almacena los archivos del sitio. Los contenedores pueden recrearse manteniendo estos volúmenes.</p><!-- /wp:paragraph -->'
        . '<!-- wp:paragraph --><p>La instalación inicial y el acceso al panel de administración se completaron correctamente.</p><!-- /wp:paragraph -->',
], true);
if (is_wp_error($id)) {
    fwrite(STDERR, $id->get_error_message());
    exit(1);
}
echo json_encode(['entrada_id' => $id, 'url' => get_permalink($id)], JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT) . "\n";
