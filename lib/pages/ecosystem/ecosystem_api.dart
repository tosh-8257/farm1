import '/backend/services/api_service.dart';
import 'ecosystem_logic.dart';

class EcosystemApi {
  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) =>
      ApiService.request(method: method, path: path, body: body);

  static Future<Map<String, dynamic>?> platformStatus() async {
    try {
      return await ApiService.request(method: 'GET', path: '/platform/status', requiresAuth: false);
    } catch (e) {
      if (routeIsMissing(e)) return null;
      return null;
    }
  }

  static Future<bool> _postExists(String path, [Map<String, dynamic>? body]) async {
    try {
      await _call('POST', path, body ?? const {});
      return true;
    } catch (e) {
      return !routeIsMissing(e);
    }
  }

  static Future<bool> _getExists(String path) async {
    try {
      await ApiService.request(method: 'GET', path: path);
      return true;
    } catch (e) {
      return !routeIsMissing(e);
    }
  }

  /// Probes each phase. A missing platform status hides everything, because
  /// that route is the first phase and is not on the current production API.
  static Future<EcosystemFlags> flags() async {
    final status = await platformStatus();
    if (status == null) return EcosystemFlags.hidden;
    if (moduleList(status) != null) return flagsFromModules(status);
    final dropship = await _postExists('/suppliers/apply');
    final stores = await _postExists('/business/stores');
    final cargo = await _postExists('/cargo/quotes');
    final dispatch = await _postExists(
      '/admin/dispatch/jobs/00000000-0000-4000-8000-000000000001/assign',
      const {'partnerId': '00000000-0000-4000-8000-000000000002'},
    );
    final settlement = await _getExists('/commerce/ai/authority');
    final catalogue = await _getExists('/merchant/dropship/catalogue');
    final orders = await _getExists('/merchant/dropship/orders');
    final cargoList = await _getExists('/cargo/shipments');
    final partnerApply = await _postExists('/partners/apply');
    final cargoAdmin = await _getExists('/admin/cargo/rates');
    return EcosystemFlags(
      platform: true,
      dropship: dropship,
      stores: stores,
      cargo: cargo,
      dispatch: dispatch,
      settlement: settlement,
      catalogue: catalogue,
      orders: orders,
      cargoList: cargoList,
      partnerApply: partnerApply,
      partnerPortal: partnerApply || dispatch,
      cargoAdmin: cargoAdmin,
      escrowPay: dropship || cargo,
      shopifyEnabled: integrationEnabled(status, 'shopify'),
      wooEnabled: integrationEnabled(status, 'woocommerce'),
      mapsVerified: integrationVerified(status, 'maps'),
      mapsEnabled: integrationEnabled(status, 'maps'),
    );
  }

  static Future<Map<String, dynamic>> applySupplier({
    required String kind,
    required String legalName,
    String? region,
  }) =>
      _call('POST', '/suppliers/apply', {
        'kind': kind,
        'legalName': legalName,
        if (region != null && region.isNotEmpty) 'region': region,
      });

  static Future<Map<String, dynamic>> mySupplier() => _call('GET', '/suppliers/me');

  static Future<Map<String, dynamic>> supplierDecision(String fulfilmentId, String decision) =>
      _call('POST', '/suppliers/fulfilments/$fulfilmentId/decision', {'decision': decision});

  /// Margin preview before import (no write).
  static Future<Map<String, dynamic>> listingPreview({required String variantId, required num retailPrice}) =>
      _call('GET', '/merchant/dropship/listings/preview?variant_id=${Uri.encodeQueryComponent(variantId)}&retail_price=$retailPrice');

  static Future<Map<String, dynamic>> merchantListings({int? page, int? limit, String? status}) =>
      _call('GET', '/merchant/dropship/listings${listSuffix(page: page, limit: limit, status: status)}');

  static Future<Map<String, dynamic>> importListing({required String variantId, required num retailPrice}) =>
      _call('POST', '/merchant/dropship/listings', {
        'variantId': variantId,
        'retailPrice': retailPrice,
      });

  static Future<Map<String, dynamic>> placeOrder({
    required String idempotencyKey,
    required String variantId,
    required int qty,
    required num retail,
  }) =>
      _call('POST', '/merchant/dropship/orders', {
        'idempotencyKey': idempotencyKey,
        'lines': [
          {'variantId': variantId, 'qty': qty, 'retail': retail},
        ],
      });

  /// Server charges the caller into escrow. The body is the PIN or biometric
  /// already used by wallet and escrow routes. No pasted transaction id.
  static Future<Map<String, dynamic>> payOrder({
    required String orderId,
    required Map<String, dynamic> auth,
  }) =>
      _call('POST', '/merchant/dropship/orders/$orderId/pay', orderPayBody(auth));

  static Future<Map<String, dynamic>> sellerEarnings() => _call('GET', '/merchant/dropship/earnings');

  static Future<Map<String, dynamic>> forwardOrder(String orderId) =>
      _call('POST', '/merchant/dropship/orders/$orderId/forward');

  static Future<Map<String, dynamic>> catalogue({String? query, String? category, int? page, int? limit}) {
    final params = <String, String>{
      if (query != null && query.isNotEmpty) 'q': query,
      if (category != null && category.isNotEmpty) 'category': category,
      if (page != null) 'page': '$page',
      if (limit != null) 'limit': '$limit',
    };
    final suffix = params.isEmpty ? '' : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    return _call('GET', '/merchant/dropship/catalogue$suffix');
  }

  static Future<Map<String, dynamic>> orders({int? page, int? limit, String? status}) =>
      _call('GET', '/merchant/dropship/orders${listSuffix(page: page, limit: limit, status: status)}');

  /// Supplier order assignments (fulfilments) for the caller's supplier profile.
  static Future<Map<String, dynamic>> supplierOrders({int? page, int? limit, String? status}) =>
      _call('GET', '/suppliers/orders${listSuffix(page: page, limit: limit, status: status)}');

  /// The caller's own supplier products.
  static Future<Map<String, dynamic>> supplierProducts({int? page, int? limit, String? status}) =>
      _call('GET', '/suppliers/products${listSuffix(page: page, limit: limit, status: status)}');

  static Future<Map<String, dynamic>> createSupplierProduct({
    required String name,
    String? category,
    String? description,
  }) =>
      _call('POST', '/suppliers/products', {
        'name': name,
        if (category != null && category.trim().isNotEmpty) 'category': category.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      });

  static Future<Map<String, dynamic>> addSupplierVariant({
    required String productId,
    required String sku,
    required num wholesalePrice,
    required int stock,
    String? imageUrl,
  }) =>
      _call('POST', '/suppliers/products/$productId/variants', {
        'sku': sku,
        'wholesalePrice': wholesalePrice,
        'stock': stock,
        if (imageUrl != null && imageUrl.trim().isNotEmpty) 'imageUrl': imageUrl.trim(),
      });

  static Future<Map<String, dynamic>> publishSupplierProduct(String productId) =>
      _call('POST', '/suppliers/products/$productId/publish');

  static Future<Map<String, dynamic>> setVariantStock({
    required String variantId,
    required String idempotencyKey,
    required int stock,
  }) =>
      _call('POST', '/suppliers/products/variants/$variantId/stock', {
        'idempotencyKey': idempotencyKey,
        'stock': stock,
      });

  static Future<Map<String, dynamic>> supplierDocument({required String kind, String? expiresAt}) =>
      _call('POST', '/suppliers/fulfilments/documents', partnerDocumentBody(kind, expiresAt: expiresAt));

  static Future<Map<String, dynamic>> supplierTracking({required String fulfilmentId, required String tracking}) =>
      _call('POST', '/suppliers/fulfilments/$fulfilmentId/tracking', {'tracking': tracking});

  /// Admin only (Commerce and Cargo ops, PR #91).
  static Future<Map<String, dynamic>> adminDeliveryJobs({int? page, String? status}) =>
      _call('GET', '/admin/commerce-ops/delivery-jobs${listSuffix(page: page, status: status)}');

  static Future<Map<String, dynamic>> adminFleetDocuments({int? page, String? state}) {
    final params = <String, String>{
      if (page != null) 'page': '$page',
      if (state != null && state.isNotEmpty) 'state': state,
    };
    final q = params.isEmpty ? '' : '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
    return _call('GET', '/admin/commerce-ops/fleet-documents$q');
  }

  static Future<Map<String, dynamic>> adminSyncJobs({int? page, String? status}) =>
      _call('GET', '/admin/commerce-ops/sync-jobs${listSuffix(page: page, status: status)}');

  static Future<Map<String, dynamic>> adminReconciliation() =>
      _call('GET', '/admin/commerce-ops/settlements/reconciliation');

  static Future<Map<String, dynamic>> cancelOrder({
    required String orderId,
    required String idempotencyKey,
    required String reason,
  }) =>
      _call('POST', '/merchant/dropship/orders/$orderId/cancel', {
        'idempotencyKey': idempotencyKey,
        'reason': reason,
      });

  static Future<Map<String, dynamic>> openReturn({
    required String orderId,
    required String idempotencyKey,
    required String reason,
  }) =>
      _call('POST', '/merchant/dropship/orders/$orderId/returns', {
        'idempotencyKey': idempotencyKey,
        'reason': reason,
      });

  static Future<Map<String, dynamic>> openDispute({
    required String orderId,
    required String idempotencyKey,
    required String reason,
  }) =>
      _call('POST', '/merchant/dropship/orders/$orderId/disputes', {
        'idempotencyKey': idempotencyKey,
        'reason': reason,
      });

  static Future<Map<String, dynamic>> stores() => _call('GET', '/business/stores');

  /// Shopify answers with `install_url`. WooCommerce connects with the keys.
  static Future<Map<String, dynamic>> connectStore({
    required String platform,
    required String shopDomain,
    String? consumerKey,
    String? consumerSecret,
  }) =>
      _call(
        'POST',
        '/business/stores',
        connectStoreBody(
          platform: platform,
          shopDomain: shopDomain,
          consumerKey: consumerKey,
          consumerSecret: consumerSecret,
        ),
      );

  static Future<Map<String, dynamic>> syncStore(String id) =>
      ApiService.request(method: 'POST', path: '/business/stores/$id/sync', timeoutSeconds: 90);

  static Future<Map<String, dynamic>> storeOrders(String id) => _call('GET', '/business/stores/$id/orders');

  static Future<Map<String, dynamic>> fulfilStoreOrder({
    required String connectionId,
    required String orderId,
    required String tracking,
    String? company,
  }) =>
      _call('POST', '/business/stores/$connectionId/orders/$orderId/fulfil', {
        'tracking': tracking,
        if (company != null && company.trim().isNotEmpty) 'company': company.trim(),
      });

  static Future<Map<String, dynamic>> disconnectStore(String id) => _call('DELETE', '/business/stores/$id');

  static Future<Map<String, dynamic>> cargoQuote({
    required String fromZone,
    required String toZone,
    required num weightKg,
    Map<String, dynamic> points = const {},
  }) =>
      _call('POST', '/cargo/quotes', {
        'fromZone': fromZone,
        'toZone': toZone,
        'weightKg': weightKg,
        ...points,
      });

  static Future<Map<String, dynamic>> shipmentTracking(String id) => _call('GET', '/cargo/shipments/$id/tracking');

  static Future<Map<String, dynamic>> cargoBook({
    required String fromZone,
    required String toZone,
    required num weightKg,
    required String idempotencyKey,
    required Map<String, dynamic> auth,
    String? pickupAddress,
    String? deliveryAddress,
    Map<String, dynamic> points = const {},
  }) =>
      _call(
        'POST',
        '/cargo/shipments',
        cargoBookBody(
          fromZone: fromZone,
          toZone: toZone,
          weightKg: weightKg,
          idempotencyKey: idempotencyKey,
          auth: auth,
          pickupAddress: pickupAddress,
          deliveryAddress: deliveryAddress,
          points: points,
        ),
      );

  static Future<Map<String, dynamic>> shipmentEvent({required String id, required String status}) =>
      _call('POST', '/cargo/shipments/$id/events', shipmentEventBody(status));

  static Future<Map<String, dynamic>> shipments({int? page, int? limit, String? status}) =>
      _call('GET', '/cargo/shipments${listSuffix(page: page, limit: limit, status: status)}');

  static Future<Map<String, dynamic>> shipment(String id) => _call('GET', '/cargo/shipments/$id');

  static Future<Map<String, dynamic>> shipmentReceipt(String id) => _call('GET', '/cargo/shipments/$id/receipt');

  static Future<Map<String, dynamic>> publicCargoZones() => _call('GET', '/cargo/zones');

  static Future<Map<String, dynamic>> cancelShipment({required String id, String? reason}) =>
      _call('POST', '/cargo/shipments/$id/cancel', {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

  static Future<Map<String, dynamic>> shipmentDispute({required String id, required String reason}) =>
      _call('POST', '/cargo/shipments/$id/disputes', {'reason': reason});

  static Future<Map<String, dynamic>> openJob(String shipmentId) =>
      _call('POST', '/admin/dispatch/shipments/$shipmentId/job');

  static Future<Map<String, dynamic>> assignJob({required String jobId, required String partnerId}) =>
      _call('POST', '/admin/dispatch/jobs/$jobId/assign', {'partnerId': partnerId});

  static Future<Map<String, dynamic>> applyPartner({
    required String kind,
    required String legalName,
    String? phone,
    String? serviceArea,
    String? companyRegistration,
  }) =>
      _call('POST', '/partners/apply', {
        'kind': kind,
        'legalName': legalName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (serviceArea != null && serviceArea.isNotEmpty) 'serviceArea': serviceArea,
        if (companyRegistration != null && companyRegistration.isNotEmpty) 'companyRegistration': companyRegistration,
      });

  static Future<Map<String, dynamic>> myPartner() => _call('GET', '/partners/me');

  static Future<Map<String, dynamic>> partnerJobs({int page = 1}) =>
      _call('GET', '/partners/jobs?page=$page');

  static Future<Map<String, dynamic>> decideJob({required String jobId, required String decision}) =>
      _call('POST', '/partners/jobs/$jobId/decision', partnerDecisionBody(decision));

  static Future<Map<String, dynamic>> setAvailability(bool online) =>
      _call('POST', '/partners/availability', partnerOnlineBody(online));

  static Future<Map<String, dynamic>> partnerEarnings() => _call('GET', '/partners/earnings');

  static Future<Map<String, dynamic>> addPartnerDocument({required String kind, String? expiresAt}) =>
      _call('POST', '/partners/documents', partnerDocumentBody(kind, expiresAt: expiresAt));

  static Future<Map<String, dynamic>> postPartnerLocation({required num lat, required num lng}) =>
      _call('POST', '/partners/location', partnerLocationBody(lat, lng));

  static Future<Map<String, dynamic>> addVehicle({
    required String category,
    required String makeModel,
    required String registration,
    required num capacityKg,
  }) =>
      _call('POST', '/partners/vehicles', {
        'category': category,
        'makeModel': makeModel,
        'registration': registration,
        'capacityKg': capacityKg,
      });

  static Future<Map<String, dynamic>> addDriver({required String legalName, required String licenceRef}) =>
      _call('POST', '/partners/drivers', {'legalName': legalName, 'licenceRef': licenceRef});

  static Future<Map<String, dynamic>> jobProof({
    required String jobId,
    required String method,
    String? reference,
  }) =>
      _call('POST', '/partners/jobs/$jobId/proof', {
        'method': method,
        if (reference != null && reference.isNotEmpty) 'reference': reference,
      });

  static Future<Map<String, dynamic>> verifyProof({required String jobId, required String code}) =>
      _call('POST', '/partners/jobs/$jobId/proof/verify', {'code': code});

  static Future<Map<String, dynamic>> deliverJob(String jobId) => _call('POST', '/partners/jobs/$jobId/deliver');

  static Future<Map<String, dynamic>> cargoRates() => _call('GET', '/admin/cargo/rates');

  static Future<Map<String, dynamic>> cargoZones() => _call('GET', '/admin/cargo/zones');

  static Future<Map<String, dynamic>> createCargoRate({
    required String fromZone,
    required String toZone,
    required num baseFeeFarm,
    required num perKgFarm,
    num? perKmFarm,
  }) =>
      _call('POST', '/admin/cargo/rates', {
        'fromZone': fromZone,
        'toZone': toZone,
        'baseFeeFarm': baseFeeFarm,
        'perKgFarm': perKgFarm,
        if (perKmFarm != null) 'perKmFarm': perKmFarm,
      });

  static Future<Map<String, dynamic>> setCargoRateActive({required String id, required bool active}) =>
      _call('PATCH', '/admin/cargo/rates/$id', {'active': active});

  static Future<Map<String, dynamic>> setCargoSplit({required int farmShareBps, required int partnerShareBps}) =>
      _call('PATCH', '/admin/cargo/split', {
        'farmShareBps': farmShareBps,
        'partnerShareBps': partnerShareBps,
      });

  static Future<Map<String, dynamic>> aiAuthority() =>
      ApiService.request(method: 'GET', path: '/commerce/ai/authority', requiresAuth: false);

  static Future<Map<String, dynamic>> recordSettlement(String orderId) =>
      _call('POST', '/admin/settlements/orders/$orderId');
}
