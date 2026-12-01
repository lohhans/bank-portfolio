/// Escapa `\`, `%` e `_` para uso literal num `LIKE ... ESCAPE '\'`.
String escapeLike(String input) =>
    input.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
