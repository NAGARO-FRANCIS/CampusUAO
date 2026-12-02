// Une page de résultats paginés par curseur.
class PageResult<T> {
  const PageResult({
    required this.items,
    required this.nextCursor,
    this.fromCache = false,
  });

  // Liste des résultats de la page actuelle.
  final List<T> items;

  // Curseur à renvoyer pour la page suivante.
  // null signifie qu'il n'y a plus de page.
  final String? nextCursor;

  // true lorsque les données proviennent de la base locale
  // parce que le serveur était injoignable.
  final bool fromCache;
}