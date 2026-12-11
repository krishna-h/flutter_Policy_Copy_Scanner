import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_policy_copy_scanner/services/policy_parser.dart';

void main() {
  test('plain "Label: value" text (OCR style)', () {
    const text = '''
ICICI Lombard General Insurance Company Ltd
Private Car Package Policy - Motor
Policy No: 3001/ABC/123456789/00/000
Name of the Insured : Mr. Rahul Sharma
Period of Insurance From 15/03/2026 To 14/03/2027
Vehicle Registration No: MH 12 AB 1234
Total IDV: Rs. 5,40,000
Total Premium Payable: Rs. 12,345.50
Mobile: +91 9876543210
Email: rahul.sharma@example.com
''';
    final p = PolicyParser().parse(text);
    expect(p.policyNumber, '3001/ABC/123456789/00/000');
    expect(p.insurerName, 'ICICI Lombard General Insurance Company Ltd');
    expect(p.policyHolderName, 'Mr. Rahul Sharma');
    expect(p.policyType, 'Motor');
    expect(p.startDate, '15/03/2026');
    expect(p.endDate, '14/03/2027');
    expect(p.vehicleNumber, 'MH12AB1234');
    expect(p.sumInsured, '540000');
    expect(p.premiumAmount, '12345.50');
    expect(p.mobile, '9876543210');
    expect(p.email, 'rahul.sharma@example.com');
  });

  test('Digit two-wheeler table layout', () {
    const text = 'Go Digit General Insurance Ltd.\n'
        'Digit Two-Wheeler Insurance\tUIN No.: IRDAN158RPMT0045V01202425\n'
        'N\tName\tTEST CUSTOMER\tVehicle Registration No.\tBR29U2763\n'
        'Address\tSOME VILLAGE,\tPartner Name\tSOME BROKER\n'
        'Mobile\txxxxxxxxx1877\tPartner Mobile No.\t8655986559\n'
        'Email\taxxxxxxxx6@gxxxxxcom\tPartner Email\tsupport@broker.com\n'
        'Policy No.\tD246798485 / 09012026\tPolicy Issue Date\tInvoice No.\tIA232376545\n'
        'M\tFrom\t10-Jan-2026 17:40:49\n'
        'FH\tPeriod of Policy\tPolicy Term\t1 Year\n'
        'IGST\tTo\t09-Jan-2027 23:59:59\n'
        'A Brok\tFrom\t--\t09-Jan-2026\n'
        'Net Premium (`)\t714.00\n'
        'http\tFinal Premium\t(`)\t842.52\n'
        'POSP INFORMATION AKA PARTNER DETAILS\n'
        'Name\tPartner Person\n'
        'Liabilty Only Policy\n'
        'Mobile Number\t9122601877\n'
        'Helpline 9000001234\n';
    final p = PolicyParser().parse(text);
    expect(p.policyNumber, 'D246798485 / 09012026');
    expect(p.insurerName, 'Go Digit General Insurance Ltd.');
    expect(p.policyHolderName, 'TEST CUSTOMER');
    expect(p.policyType, 'Motor');
    expect(p.startDate, '10/01/2026');
    expect(p.endDate, '09/01/2027');
    expect(p.premiumAmount, '842.52');
    expect(p.sumInsured, isNull);
    expect(p.thirdPartyOnly, isTrue);
    expect(p.vehicleNumber, 'BR29U2763');
    expect(p.mobile, '9122601877',
        reason: 'masked xxxxxxxxx1877 completed from page 2; partner 8655986559 not used');
    expect(p.email, isNull, reason: 'masked; partner email must not be used');
  });

  test('Bajaj private car layout', () {
    const text = 'Bajaj General Insurance Limited\n'
        '(Formerly known as Bajaj Allianz General Insurance Co. Ltd.)\n'
        'Transcript of Proposal for Private Car Package Policy\n'
        "We wish to inform you that the contract under policy number 'OG-27-2406-1801-00001137' has been finalized\n"
        '1. Proposer Name\t: TEST PERSON\n'
        '3. Proposer Mobile Number\t: ******2828\n'
        '5. Proposer e-mail id\t: ************007@GMAIL.COM\n'
        'Engine Number Chassis Number Vehicle IDV (in\tElectrical\tNon-Electrical CNG/LPG Unit Total IDV (in\n'
        'IDV (in Rs.) IDV (in Rs.)\tIDV (in Rs.)\n'
        'G12BN936155 MA3ERLF1S00 2,70,000.00\t0\t0\t0\t2,70,000.00\n'
        '1. Period of Insurance\t: From 13-JUL-2026 00:01(Hrs)\n'
        'To 12-JUL-2027 Midnight\n'
        '(ii) Previous Policy No : OG-26-2406-1801-00001052, Previous Policy Expiry Date :12-JUL-26\n'
        'Insured Name TEST PERSON\tPolicy Number\tOG-27-2406-1801-00001137\n'
        'JH05CZ7510\tJH05-JAMSHEDPUR\tG12BN936155\t5 STR AC\n'
        'Total Premium (Net Premium) (A+B)\t9,522.00 Total Act Premium - B\t3,466.00\n'
        'Final Premium ( Rupees Eleven Thousand\t11,236.00\n'
        'Contact our 24 Hour Call Centre PH:0651-2531500/9262897654\n';
    final p = PolicyParser().parse(text);
    expect(p.policyNumber, 'OG-27-2406-1801-00001137');
    expect(p.insurerName, 'Bajaj General Insurance Limited');
    expect(p.policyHolderName, 'TEST PERSON');
    expect(p.policyType, 'Motor');
    expect(p.startDate, '13/07/2026');
    expect(p.endDate, '12/07/2027');
    expect(p.premiumAmount, '11236.00');
    expect(p.sumInsured, '270000.00');
    expect(p.thirdPartyOnly, isFalse);
    expect(p.vehicleNumber, 'JH05CZ7510');
    expect(p.mobile, isNull);
    expect(p.email, isNull);
  });

  test('normalizes date formats', () {
    expect(PolicyParser.normalizeDate('5-Jan-2026'), '05/01/2026');
    expect(PolicyParser.normalizeDate('2026-07-09'), '09/07/2026');
    expect(PolicyParser.normalizeDate('1.2.26'), '01/02/2026');
    expect(PolicyParser.normalizeDate('13-JUL-2026'), '13/07/2026');
  });

  test('masked mobile with two matching numbers stays blank', () {
    const text = 'Mobile\txxxxxx1877\nCall 9122601877 or 9333331877\n';
    expect(PolicyParser().parse(text).mobile, isNull);
  });

  test('unmasked labelled mobile and email are read directly', () {
    const text = 'Proposer Mobile No.\t: 9876543210\tPartner Mobile\t8655986559\n'
        'Email\tme@example.com\tPartner Email\tsupport@broker.com\n';
    final p = PolicyParser().parse(text);
    expect(p.mobile, '9876543210');
    expect(p.email, 'me@example.com');
  });

  test('Health policy takes Sum Insured', () {
    const text = 'Star Health and Allied Insurance Co. Ltd.\n'
        'Family Health Optima Insurance Plan - Mediclaim\n'
        'Policy Number\t11240034567800\n'
        'Proposer Name\tTEST PERSON\n'
        'Basic Sum Insured\tRs. 5,00,000\n'
        'Cumulative Bonus\tRs. 50,000\n'
        'Total Premium Payable\tRs. 18,450\n';
    final p = PolicyParser().parse(text);
    expect(p.policyType, 'Health');
    expect(p.sumInsured, '500000');
    expect(PolicyParser.coverLabel(p.policyType), 'Sum Insured');
  });

  test('Life policy takes Sum Assured', () {
    const text = 'HDFC Life Insurance Company Limited\n'
        'HDFC Life Click 2 Protect - Term Plan - Life Insurance\n'
        'Policy No.\t24567890\n'
        'Name of the Policyholder\tTEST PERSON\n'
        'Sum Assured on Death\tRs. 1,00,00,000\n'
        'Annual Premium\t12,500\n';
    final p = PolicyParser().parse(text);
    expect(p.policyType, 'Life');
    expect(p.sumInsured, '10000000');
    expect(PolicyParser.coverLabel(p.policyType), 'Sum Assured');
  });

  test('Motor ignores Sum Insured for paid driver and uses IDV', () {
    const text = 'Private Car Package Policy - Motor\n'
        'Sum Insured for Paid Driver\t: Rs. 2,00,000\n'
        'Insured Declared Value (IDV)\tRs. 4,25,000\n';
    final p = PolicyParser().parse(text);
    expect(p.policyType, 'Motor');
    expect(p.sumInsured, '425000');
    expect(PolicyParser.coverLabel(p.policyType), 'IDV');
  });

  test('ICICI health stacked layout', () {
    const text = 'Dear Test Person,\n'
        'Claim Services\n'
        'Email id\n'
        'customersupport@icicilombard.com\n'
        'Policyholder Details\n'
        'ProposerName\n'
        'Test Person\n'
        'Email ID\n'
        'ra***********@gmail.com\n'
        'Mobile Number\n'
        '80******01\n'
        'Policy Details\n'
        'Policy Number\n'
        '100051827700\n'
        'Policy Start Date & Time\n'
        'March     31, 2026, 00:00 hrs\n'
        'Policy End Date & Time\n'
        'March     30, 2027, 23:59 hrs\n'
        'Premium Details\n'
        'Basic Premium (1)\n'
        'Total Tax Payable (1)\n'
        'Stamp Duty (1)\n'
        'Total Premium (1) \n'
        '18,527.72\n'
        '0.00\n'
        '1.00\n'
        '18,529.00\n'
        ' Sum Insured (1)**\n'
        '10,00,000\n'
        ' Loyalty Bonus (1)\n'
        '0\n'
        'Health insurance mediclaim hospitalisation\n'
        'Agent Details\n'
        'Mobile Number \n'
        '8655986559\n'
        'ICICI Lombard General Insurance Co. Ltd. Mumbai\n';
    final p = PolicyParser().parse(text);
    expect(p.policyNumber, '100051827700');
    expect(p.insurerName, 'ICICI Lombard General Insurance Co. Ltd.');
    expect(p.policyHolderName, 'Test Person');
    expect(p.policyType, 'Health');
    expect(p.startDate, '31/03/2026');
    expect(p.endDate, '30/03/2027');
    expect(p.premiumAmount, '18529.00', reason: 'Total Premium is the 4th stacked value; (1) is the rupee glyph');
    expect(p.sumInsured, '1000000');
    expect(p.mobile, isNull, reason: 'masked; agent number must not be used');
    expect(p.email, isNull, reason: 'masked; insurer helpdesk email must not be used');
  });

  test('month-first dates', () {
    expect(PolicyParser.normalizeDate('March 31, 2026'), '31/03/2026');
    expect(PolicyParser.normalizeDate('Mar 30 2027'), '30/03/2027');
  });

  test('mobile from Tel No and similar labels', () {
    String? mobile(String t) => PolicyParser().parse(t).mobile;
    expect(mobile('Tel No\t: 9876543210\n'), '9876543210');
    expect(mobile('Tel. No.: +91 98765 43210\n'), '9876543210');
    expect(mobile('Telephone Number\n98765-43210\n'), '9876543210');
    expect(mobile('Mob No : 09876543210\n'), '9876543210');
    expect(mobile('Cell\t9876543210\n'), '9876543210');
    expect(mobile('Contact No.\t9876543210\n'), '9876543210');
    expect(mobile('Contact our branch at PH:0651-2531500/9262897654\n'), isNull,
        reason: 'sentence starting with Contact is not a label');
    expect(mobile('Tel No : 040-23456789 / 9876543210\n'), '9876543210',
        reason: 'landline skipped, mobile in same value used');
  });

  test('landline Tel No then customer mobile', () {
    const text = 'Issuing Office Address\n'
        'Tel No : 040-23456789\n'
        'Insured Details\n'
        'Insured Name\tTEST PERSON\n'
        'Tel No\t9876543210\n';
    expect(PolicyParser().parse(text).mobile, '9876543210');
  });

  test('agent section numbers are ignored', () {
    const text = 'Insured Name\tTEST PERSON\n'
        'Agent Details\n'
        'Agent Name\n'
        'SOME BROKER\n'
        'Tel No\n'
        '9000012345\n';
    expect(PolicyParser().parse(text).mobile, isNull);
  });
}
