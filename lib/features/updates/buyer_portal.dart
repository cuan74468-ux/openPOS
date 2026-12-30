// Optional public storefront ID reviewed at build time. Only the payment
// provider authenticates buyers. Never copy an order link into the app.
Uri? buyerPortal(
    [String store = const String.fromEnvironment('BAYO_MAYAR_STORE')]) {
  if (!RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$').hasMatch(store)) {
    return null;
  }
  return Uri.https('$store.myr.id', '/portal');
}
