import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/business_intelligence/bi_books_page.dart';
import 'package:farm/pages/business_intelligence/business_intelligence_page.dart';

void main() {
  test('books helpers', () {
    expect(biCategoryType('income'), 'income');
    expect(biCategoryType('bill'), 'expense');
    expect(biCategoryType('loan_received'), isNull);
    expect(biNeedsMethod('invoice'), isFalse);
    expect(biNeedsMethod('expense'), isTrue);
    expect(biBooksPath(BiScope.business, 'entries'), '/business-intelligence/books/entries?business=true');
    expect(biBooksPath(BiScope.merchant, 'cash-flow?from=x'), '/business-intelligence/books/cash-flow?from=x&business=false');
  });
}
