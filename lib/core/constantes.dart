/// Límite de libros descargados que se usa solo mientras el servidor no ha
/// respondido (o si no manda `limite_descargas`). La fuente de verdad es el
/// servidor (`LIMITE_DESCARGAS` en el backend); la interfaz siempre muestra
/// el `limiteDescargas` que recibe.
const int limiteDescargasPorDefecto = 10;
