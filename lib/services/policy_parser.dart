/// Step 4: identify policy fields from raw text using regex + parsing logic.
///
/// Input is either layout text from [PdfTextService] (one visual row per line,
/// table cells separated by TAB) or plain OCR text (no TABs). Every field is
/// looked up as "label cell -> value" first, then by a whole-text fallback.
class ParsedPolicy {
  String? policyNumber;
  String? insurerName;
  String? policyHolderName;
  String? policyType;
  String? startDate;
  String? endDate;
  String? premiumAmount;
  String? sumInsured;
  String? vehicleNumber;
  String? mobile;
  String? email;

  /// Motor "Liability Only" / third-party policies carry no IDV.
  bool thirdPartyOnly = false;

  Map<String, String?> toMap() => {
        'policyNumber': policyNumber,
        'insurerName': insurerName,
        'policyHolderName': policyHolderName,
        'policyType': policyType,
        'startDate': startDate,
        'endDate': endDate,
        'premiumAmount': premiumAmount,
        'sumInsured': sumInsured,
        'vehicleNumber': vehicleNumber,
        'mobile': mobile,
        'email': email,
      };

  int get matchedCount =>
      toMap().values.where((v) => v != null && v.isNotEmpty).length;
}

class PolicyParser {
  /// Known insurers; the one mentioned earliest in the document wins.
  static const _insurers = [
    'Go Digit', 'Digit Insurance', 'ICICI Lombard', 'HDFC ERGO',
    'Bajaj General', 'Bajaj Allianz', 'Tata AIG', 'New India Assurance',
    'United India Insurance', 'Oriental Insurance', 'National Insurance',
    'Reliance General', 'SBI General', 'Kotak Mahindra General',
    'Kotak General', 'Zurich Kotak', 'Acko', 'Royal Sundaram',
    'Cholamandalam MS', 'Future Generali', 'Generali Central', 'IFFCO Tokio',
    'Liberty General', 'Magma HDI', 'Magma General', 'Shriram General',
    'Universal Sompo', 'Star Health', 'Niva Bupa', 'Care Health',
    'Aditya Birla', 'ManipalCigna', 'Zuno', 'Navi General', 'Raheja QBE',
    'HDFC Life', 'ICICI Prudential', 'SBI Life', 'Max Life', 'Axis Max Life',
    'Tata AIA', 'LIC',
  ];

  static const _types = {
    'Motor': ['motor', 'vehicle', 'private car', 'two wheeler', 'two-wheeler',
      'od premium', 'third party liability', 'idv'],
    'Health': ['health', 'mediclaim', 'hospitalisation', 'hospitalization'],
    'Life': ['life insurance', 'term plan', 'sum assured', 'death benefit'],
    'Travel': ['travel insurance', 'trip'],
    'Home': ['home insurance', 'householder', 'home structure'],
  };

  /// Indian RTO state codes, used to validate registration numbers.
  static const _stateCodes = {
    'AN', 'AP', 'AR', 'AS', 'BR', 'CG', 'CH', 'DD', 'DL', 'DN', 'GA', 'GJ',
    'HP', 'HR', 'JH', 'JK', 'KA', 'KL', 'LA', 'LD', 'MH', 'ML', 'MN', 'MP',
    'MZ', 'NL', 'OD', 'OR', 'PB', 'PY', 'RJ', 'SK', 'TG', 'TN', 'TR', 'TS',
    'UK', 'UP', 'UA', 'WB',
  };

  static const _date =
      r'(\d{1,2}[\/\-.]\d{1,2}[\/\-.]\d{2,4}|\d{1,2}[\s\-\/]?(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*[\s\-\/,]*\d{2,4}|(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*\.?\s+\d{1,2},?\s+\d{4}|\d{4}-\d{2}-\d{2})';
  static const _amount = r'([\d,]+(?:\.\d{1,2})?)';
  static final _masked = RegExp(r'[xX*]{3,}');

  /// Unit / footnote marks after a label: "(Rs)", "(in Rs.)", "**".
  static const _labelNoise = r'(?:\((?:Rs\.?|in\s*Rs\.?|INR)\)\s*|\*+\s*)*';
  static final _amountRow =
      RegExp(r'^(?:Rs\.?|INR|₹)?\s*(\d[\d,]*(?:\.\d{1,2})?)$');

  static final _mobileIn =
      RegExp(r'(?<![\d])(?:\+?91[\s\-]?|0)?([6-9]\d{4}[\s\-]?\d{5})(?![\d])');
  static final _companyContact = RegExp(
    r'^(?:customer\s*support|customer\s*care|care|careforyou|support|help|helpdesk|info|noreply|no-reply|grievance|claims?|service)[\w.\-]*@',
    caseSensitive: false,
  );

  late List<List<String>> _rows;

  ParsedPolicy parse(String raw) {
    // Some PDFs render "(₹)" as "(1)" or "(`)": normalise so it is never
    // mistaken for an amount.
    final text = raw.replaceAll('\r', '').replaceAllMapped(
          RegExp(r'([A-Za-z.])\s*\((?:1|`|₹)\)'),
          (m) => '${m[1]} (Rs)',
        );
    _rows = text
        .split('\n')
        .map((l) => l.split('\t').map((c) => c.trim()).toList())
        .toList();
    final p = ParsedPolicy();

    p.policyNumber = _cell(
          [r'Policy\s*(?:No|Number|#)\.?', r'Certificate\s*(?:No|Number)\.?', r'Policy\s*ID'],
          // Keep suffixes like "D246798485 / 09012026".
          r'([A-Z0-9][A-Z0-9\/\-]{5,}(?:\s*\/\s*[A-Z0-9\-]{2,})*)',
        ) ??
        _firstGroup(text, r"policy\s*(?:no|number)\.?\s*[:'\x22]*\s*([A-Z0-9][A-Z0-9\/\-]{5,})");

    final name = _cell(
      [
        r'(?:Proposer|Insured|Policy\s*holder|Customer|Owner)(?:\x27s)?\s*Name',
        r'Name\s*of\s*(?:the\s*)?(?:Insured|Proposer|Policy\s*holder)',
        r'(?:Insured|Proposer|Policy\s*holder)',
        r'Name(?!\s*of)',
      ],
      r"((?:Mr|Mrs|Ms|Miss|Dr|Shri|Smt)?\.?\s*[A-Za-z][A-Za-z.' ]{1,60})",
      accept: (v) => !RegExp(r'\b(address|details|number|code|nominee|name)\b',
              caseSensitive: false)
          .hasMatch(v),
    );
    p.policyHolderName =
        (name ?? _firstGroup(text, r'Dear\s+(?:Mr\.?|Mrs\.?|Ms\.?)?\s*([A-Z][A-Za-z. ]{2,60}),'))
            ?.replaceAll(RegExp(r'\s+'), ' ')
            .trim();
    p.policyNumber = p.policyNumber?.replaceAll(RegExp(r'\s+'), ' ');

    p.insurerName = _insurer(text);
    p.policyType = _type(text);
    _period(text, p);

    const premiumLabels = [
      r'Final\s*Premium',
      r'Total\s*Premium\s*(?:Payable|Paid|\(incl)',
      r'Gross\s*Premium',
      r'Total\s*Premium',
      r'Total\s*Amount',
      r'Premium\s*(?:Amount|Paid|Payable)',
      r'Net\s*Premium',
    ];
    p.premiumAmount =
        _stackedAmount(premiumLabels) ?? _amountFor(premiumLabels, text);
    p.sumInsured = _coverAmount(p.policyType, text);
    p.thirdPartyOnly = p.policyType == 'Motor' &&
        p.sumInsured == null &&
        RegExp(r'Liabi?li?ty\s*Only|Third[\s\-]*Party\s*Only|\bTP\s*Only|Act\s*Only|Stand[\s\-]*alone\s*TP',
                caseSensitive: false)
            .hasMatch(text);

    p.vehicleNumber = _cell(
          [r'(?:Vehicle\s*)?Registration\s*(?:No|Number|Num-?)\.?', r'Reg(?:n|istration)?\.?\s*No\.?'],
          r'([A-Z]{2}[\s\-]?\d{1,2}[\s\-]?[A-Z]{0,3}[\s\-]?\d{1,4})',
          accept: _validReg,
        ) ??
        RegExp(r'\b([A-Z]{2}[\s\-]?\d{1,2}[\s\-]?[A-Z]{1,3}[\s\-]?\d{4})\b')
            .allMatches(text.toUpperCase())
            .map((m) => m.group(1)!)
            .where(_validReg)
            .firstOrNull;
    p.vehicleNumber = p.vehicleNumber?.replaceAll(RegExp(r'[\s\-]'), '');

    // Customer contact: only the first labelled value counts, so partner /
    // POSP / helpline numbers are never taken on their own. A masked value
    // (xxxxxxxxx1877) is completed from a full number elsewhere in the PDF
    // whose visible characters match; otherwise it is left blank.
    final mobiles = _mobileIn
        .allMatches(text)
        .map((m) => m.group(1)!.replaceAll(RegExp(r'[\s\-]'), ''))
        .toList();
    p.mobile = _contact(
      // Mobile / Mob / Cell / Tel / Telephone / Phone / Contact (+ No/Number)
      [
        r'(?:Proposer|Insured|Customer|Policy\s*holder)?(?:\x27s)?\s*'
            r'(?:(?:Mobile|Mob|Cell|Tel(?:ephone)?|Ph(?:one)?)\.?\s*(?:No|Number|Num)?|Contact\s*(?:No|Number))\.?',
      ],
      // Any 10-digit Indian mobile in the value ("040-2345678 / 98765 43210").
      read: (v) => _mobileIn.firstMatch(v)?.group(1)?.replaceAll(RegExp(r'[\s\-]'), ''),
      maskedToken: RegExp(r'^([xX*\d]{10,13})'),
      candidates: mobiles,
    );
    final emails = RegExp(r'[\w.+\-]+@[\w\-]+\.[\w.\-]*[A-Za-z]')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toList();
    p.email = _contact(
      [r'(?:Proposer|Insured|Customer)?\s*E-?mail\s*(?:id|address)?'],
      read: (v) => RegExp(r'^([\w.+\-]+@[\w\-]+\.[\w.\-]*[A-Za-z])').firstMatch(v)?.group(1),
      maskedToken: RegExp(r'^(\S*@\S*)'),
      candidates: emails,
    );
    return p;
  }

  // ---------------------------------------------------------------- cells --

  /// Yields the text that follows [label]: the rest of the same cell, or the
  /// next cell when the label fills its cell. Leading ":" is stripped.
  Iterable<(int, String)> _valuesAfter(String label) sync* {
    final re = RegExp(
      '^(?:\\(?[ivx\\d]+[.)]\\s*)?(?:$label)\\s*$_labelNoise[:.\\-#]*\\s*(.*)\$',
      caseSensitive: false,
    );
    for (var r = 0; r < _rows.length; r++) {
      final cells = _rows[r];
      for (var i = 0; i < cells.length; i++) {
        final m = re.firstMatch(cells[i]);
        if (m == null) continue;
        var v = m.group(1)!;
        if (v.isEmpty && i + 1 < cells.length) v = cells[i + 1];
        // Label alone at the end of its row: value is on the next line.
        if (v.isEmpty && i == cells.length - 1 && r + 1 < _rows.length) {
          v = _rows[r + 1].first;
        }
        v = v.replaceFirst(RegExp(r'^[:\s]+'), '');
        if (v.isNotEmpty) yield (r, v);
      }
    }
  }

  String? _cell(List<String> labels, String valuePattern,
      {bool Function(String)? accept}) {
    final re = RegExp('^$valuePattern');
    for (final label in labels) {
      for (final (_, v) in _valuesAfter(label)) {
        final m = re.firstMatch(v);
        final value = m?.group(1)?.trim();
        if (value != null && value.isNotEmpty && (accept?.call(value) ?? true)) {
          return value;
        }
      }
    }
    return null;
  }

  /// Customer contact from labelled values, in document order:
  /// * values in an agent / partner / branch section are skipped;
  /// * a value with no usable contact (landline, toll-free, helpdesk email)
  ///   is skipped and the next label is tried;
  /// * a masked value is completed only from the one candidate in the
  ///   document that fits the mask, else left blank.
  String? _contact(
    List<String> labels, {
    required String? Function(String) read,
    required RegExp maskedToken,
    required List<String> candidates,
  }) {
    for (final label in labels) {
      for (final (row, v) in _valuesAfter(label)) {
        if (_inAgentSection(row)) continue;
        if (!_masked.hasMatch(v)) {
          final value = read(v);
          if (value == null || _companyContact.hasMatch(value)) continue;
          return value;
        }
        final token = maskedToken.firstMatch(v)?.group(1);
        if (token == null) return null;
        final pattern = RegExp(
          '^${token.split(RegExp(r'[xX*]+')).map(RegExp.escape).join(r'\S+')}\$',
          caseSensitive: false,
        );
        final matches = candidates.where(pattern.hasMatch).toSet();
        return matches.length == 1 ? matches.first : null;
      }
    }
    return null;
  }

  static final _agentHeading = RegExp(
    r'^(?:POSP|Agent|Partner|Broker|Intermediary|Servicing|Branch|Issuing\s*Office|Office)\b.*\b(?:Details|Information|Info|Address)\b',
    caseSensitive: false,
  );
  static final _customerHeading = RegExp(
    r'^(?:Insured|Proposer|Policy\s*holder|Customer|Personal)\b.*\bDetails\b',
    caseSensitive: false,
  );

  /// True when the nearest section heading above [row] is an agent /
  /// partner / branch heading.
  bool _inAgentSection(int row) {
    for (var r = row - 1; r >= 0 && r >= row - 8; r--) {
      if (_rows[r].length != 1) continue;
      final line = _rows[r].first;
      if (_customerHeading.hasMatch(line)) return false;
      if (_agentHeading.hasMatch(line)) return true;
    }
    return false;
  }

  String? _firstGroup(String text, String pattern) =>
      RegExp(pattern, caseSensitive: false).firstMatch(text)?.group(1);

  /// What the cover amount is called for each policy type.
  static String coverLabel(String? policyType) => switch (policyType) {
        'Motor' => 'IDV',
        'Life' => 'Sum Assured',
        _ => 'Sum Insured',
      };

  /// Motor -> IDV, Health (and others) -> Sum Insured, Life -> Sum Assured.
  String? _coverAmount(String? type, String text) {
    final List<String> labels;
    switch (type) {
      case 'Motor':
        final table = _tableAmount([r'Total\s*IDV', r'Total\s*Value']);
        if (table != null) return table;
        labels = [
          r'Total\s*IDV',
          r'(?:Insured\s*Declared\s*Value|Vehicle\s*IDV)(?:\s*\(IDV\))?',
          r'\bIDV',
        ];
      case 'Life':
        labels = [
          r'(?:Basic\s*|Total\s*|Base\s*)?Sum\s*Assured(?:\s*on\s*Death)?',
          r'Death\s*Benefit',
          r'Cover(?:age)?\s*Amount',
        ];
      case null:
        labels = [
          r'(?:Basic\s*|Total\s*|Base\s*)?Sum\s*(?:Insured|Assured)(?!\s*for)',
          r'Total\s*IDV',
          r'\bIDV',
          r'Cover(?:age)?\s*Amount',
        ];
      default:
        labels = [
          r'(?:Basic\s*|Total\s*|Base\s*|Annual\s*)?Sum\s*Insured(?!\s*for)',
          r'Cover(?:age)?\s*Amount',
        ];
    }
    return _stackedAmount(labels) ?? _amountFor(labels, text);
  }

  // -------------------------------------------------------------- amounts --

  String? _amountFor(List<String> labels, String text) {
    for (final label in labels) {
      final m = RegExp(
        '(?<!Previous\\s)$label[^\\n\\d]{0,40}?(?:Rs\\.?|INR|₹)?\\s*$_amount',
        caseSensitive: false,
      ).firstMatch(text);
      final v = _cleanAmount(m?.group(1));
      if (v != null) return v;
    }
    return null;
  }

  /// Stacked layout: a block of label lines followed by a block of value
  /// lines in the same order, e.g.
  ///   Basic Premium / Total Tax / Stamp Duty / Total Premium
  ///   18,527.72 / 0.00 / 1.00 / 18,529.00
  /// Also covers the simple case of one label with its value on the next line.
  String? _stackedAmount(List<String> labels) {
    for (final label in labels) {
      final re = RegExp('^(?:$label)\\s*$_labelNoise:?\\s*\$', caseSensitive: false);
      for (var r = 0; r < _rows.length; r++) {
        if (_rows[r].length != 1 || !re.hasMatch(_rows[r].first)) continue;
        // Skip the remaining label lines of the block.
        var k = r + 1;
        while (k < _rows.length && k <= r + 8 && _rows[k].length == 1 &&
            _rows[k].first.isNotEmpty && !_amountRow.hasMatch(_rows[k].first)) {
          k++;
        }
        if (k >= _rows.length || _rows[k].length != 1 || !_amountRow.hasMatch(_rows[k].first)) {
          continue;
        }
        final values = <String>[];
        for (var j = k; j < _rows.length && _rows[j].length == 1; j++) {
          final m = _amountRow.firstMatch(_rows[j].first);
          if (m == null) break;
          values.add(m.group(1)!);
        }
        final idx = values.length - 1 - (k - 1 - r);
        if (idx < 0) continue;
        final v = _cleanAmount(values[idx]);
        if (v != null) return v;
      }
    }
    return null;
  }

  /// For a table header cell with no value beside it, read the value row
  /// below and take the cell in the same column (counted from the right).
  String? _tableAmount(List<String> labels) {
    for (final label in labels) {
      final re = RegExp('(?:$label)', caseSensitive: false);
      for (var r = 0; r < _rows.length; r++) {
        final cells = _rows[r];
        final i = cells.indexWhere(re.hasMatch);
        if (i < 0) continue;
        final fromEnd = cells.length - 1 - i;
        for (var k = r + 1; k < _rows.length && k <= r + 5; k++) {
          final amounts = _rows[k]
              .map((c) => RegExp(r'([\d,]*\d(?:\.\d{1,2})?)$').firstMatch(c)?.group(1))
              .toList();
          if (amounts.whereType<String>().length < 2) continue;
          final j = amounts.length - 1 - fromEnd;
          if (j >= 0) return _cleanAmount(amounts[j]);
        }
      }
    }
    return null;
  }

  String? _cleanAmount(String? raw) {
    if (raw == null) return null;
    final v = raw.replaceAll(',', '');
    return (double.tryParse(v) ?? 0) > 0 ? v : null;
  }

  // ---------------------------------------------------------------- dates --

  void _period(String text, ParsedPolicy p) {
    // "From 10-Jan-2026 ... To 09-Jan-2027", possibly across table rows.
    final period = RegExp(
      '\\bFrom\\b[^\\n\\d]{0,12}$_date[\\s\\S]{0,160}?\\b(?:To|Till|Upto)\\b[^\\n\\d]{0,25}$_date',
      caseSensitive: false,
    ).firstMatch(text);
    if (period != null) {
      p.startDate = normalizeDate(period.group(1)!);
      p.endDate = normalizeDate(period.group(2)!);
    }
    p.startDate ??= _labelledDate(text, [
      r'(?:Policy\s*)?(?:Start|Commencement|Inception|Effective)\s*Date',
      r'Valid\s*From',
    ]);
    p.endDate ??= _labelledDate(text, [
      r'(?:Policy\s*)?(?:End|Expiry|Expiration|Maturity)\s*Date',
      r'Valid\s*(?:Till|Upto|Up\s*to|To)',
    ]);
  }

  String? _labelledDate(String text, List<String> labels) {
    for (final label in labels) {
      // Value on the same line, or alone on the next line.
      for (final m in RegExp('$label[^\\n\\d]{0,25}(?:\\n[^\\n\\d]{0,5})?$_date', caseSensitive: false)
          .allMatches(text)) {
        final lineStart = text.lastIndexOf('\n', m.start) + 1;
        if (RegExp('previous', caseSensitive: false)
            .hasMatch(text.substring(lineStart, m.start))) {
          continue;
        }
        return normalizeDate(m.group(1)!);
      }
    }
    return null;
  }

  // ------------------------------------------------------- insurer / type --

  String? _insurer(String text) {
    String? best;
    var bestPos = text.length;
    final lower = text.toLowerCase();
    for (final name in _insurers) {
      final m = RegExp('\\b${RegExp.escape(name.toLowerCase())}\\b').firstMatch(lower);
      if (m != null && m.start < bestPos) {
        bestPos = m.start;
        best = name;
      }
    }
    if (best != null) {
      // Expand to the legal name, e.g. "Go Digit General Insurance Ltd".
      final full = RegExp(
        '${RegExp.escape(best)}[A-Za-z &.]{0,30}?(?:Insurance|Assurance)(?:\\s+(?:Company|Co\\.?))?(?:\\s+(?:Ltd|Limited)\\b\\.?)?',
        caseSensitive: false,
      ).matchAsPrefix(text, bestPos)?.group(0) ??
          // Earliest mention may be a URL or signature; use the legal name
          // wherever it appears.
          RegExp(
            '${RegExp.escape(best)}[A-Za-z &.]{0,30}?(?:Insurance|Assurance)(?:\\s+(?:Company|Co\\.?))?\\s+(?:Ltd|Limited)\\b\\.?',
            caseSensitive: false,
          ).firstMatch(text)?.group(0);
      return _titleCase((full ?? text.substring(bestPos, bestPos + best.length)).trim());
    }
    return RegExp(r'([A-Z][A-Za-z&. ]{2,40}(?:Insurance|Assurance)\s*(?:Co(?:mpany)?\.?\s*)?(?:Ltd|Limited)?)')
        .firstMatch(text)
        ?.group(1)
        ?.trim();
  }

  /// "BAJAJ GENERAL INSURANCE LIMITED" -> "Bajaj General Insurance Limited";
  /// mixed-case names and acronyms (HDFC, ICICI) are kept.
  String _titleCase(String s) => s != s.toUpperCase()
      ? s
      : s.split(' ').map((w) {
          if (w.length <= 5 && !RegExp(r'^(LTD|LTD\.|CO\.?)$').hasMatch(w) &&
              _insurers.any((n) => n.split(' ').contains(w))) {
            return w;
          }
          return w.isEmpty ? w : w[0] + w.substring(1).toLowerCase();
        }).join(' ');

  String? _type(String text) {
    final lower = text.toLowerCase();
    String? best;
    var bestScore = 0;
    _types.forEach((type, keywords) {
      final score = keywords
          .map((k) => RegExp(RegExp.escape(k)).allMatches(lower).length)
          .fold<int>(0, (a, b) => a + b);
      if (score > bestScore) {
        bestScore = score;
        best = type;
      }
    });
    return best;
  }

  bool _validReg(String v) {
    final s = v.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
    return s.length >= 7 &&
        _stateCodes.contains(s.substring(0, 2)) &&
        !RegExp(r'(JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)\d{2,4}$').hasMatch(s);
  }

  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };

  /// Normalises any supported date format to dd/MM/yyyy.
  static String? normalizeDate(String raw) {
    final s = raw.trim();
    int? d, mo, y;

    var m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (m != null) {
      y = int.parse(m.group(1)!);
      mo = int.parse(m.group(2)!);
      d = int.parse(m.group(3)!);
    }
    m ??= RegExp(r'^(\d{1,2})[\/\-.](\d{1,2})[\/\-.](\d{2,4})$').firstMatch(s);
    if (d == null && m != null) {
      d = int.parse(m.group(1)!);
      mo = int.parse(m.group(2)!);
      y = int.parse(m.group(3)!);
    }
    if (d == null) {
      m = RegExp(r'^(\d{1,2})[\s\-\/]?([A-Za-z]{3})[a-z]*[\s\-\/,]*(\d{2,4})$')
          .firstMatch(s);
      if (m != null) {
        d = int.parse(m.group(1)!);
        mo = _months[m.group(2)!.toLowerCase()];
        y = int.parse(m.group(3)!);
      }
    }
    if (d == null) {
      // "March 31, 2026" / "Mar 31 2026"
      m = RegExp(r'^([A-Za-z]{3})[a-z]*\.?\s+(\d{1,2}),?\s+(\d{4})$').firstMatch(s);
      if (m != null) {
        mo = _months[m.group(1)!.toLowerCase()];
        d = int.parse(m.group(2)!);
        y = int.parse(m.group(3)!);
      }
    }
    if (d == null || mo == null || y == null) return null;
    if (y < 100) y += 2000;
    if (d < 1 || d > 31 || mo < 1 || mo > 12) return null;
    return '${d.toString().padLeft(2, '0')}/${mo.toString().padLeft(2, '0')}/$y';
  }
}
