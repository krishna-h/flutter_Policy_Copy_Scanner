# flutter_Policy_Copy_Scanner

A Flutter app that reads an insurance policy PDF, works out the policy
details automatically, fills them into a form for review, and saves the
policy on the device. Everything runs on the phone: no server and no upload.

## How it works

| Step | What happens | Built with |
|---|---|---|
| 1. Upload policy PDF | User picks one PDF | `file_picker` |
| 2. Read PDF | Text layer is extracted and rebuilt row by row from word positions, so table labels stay next to their values | `syncfusion_flutter_pdf` |
| 3. OCR if required | Scanned PDFs (almost no text) are rendered page by page and read with on-device OCR | `pdfx` + Google ML Kit Text Recognition |
| 4. Identify policy fields | Regex and parsing rules find each field | Dart (`PolicyParser`) |
| 5. Auto-populate the form | Fields fill in for the user to check and edit | GetX controller |
| 6. Save policy | Stored locally; list, edit and delete on the home screen | Hive |

## Fields extracted

- Policy number (full form, e.g. `D246798485 / 09012026`)
- Insurer (full legal name, e.g. `Bajaj General Insurance Limited`)
- Policy holder name
- Policy type: Motor, Health, Life, Travel or Home
- Start and end dates (normalised to `dd/MM/yyyy`)
- Premium (Final / Total premium, preferred over Net premium)
- Cover amount, by policy type:
  - **Motor** → **IDV**
  - **Health** → **Sum Insured**
  - **Life** → **Sum Assured**
- Vehicle registration number (Motor only; checked against Indian state codes)
- Mobile number and email

## Parsing rules worth knowing

- **Table layouts:** values are read from the cell beside a label, from the
  line below it, or from a stacked block (four labels followed by four values
  are paired by position).
- **Masked contacts:** a value like `xxxxxxxxx1877` is completed only when
  exactly one full number elsewhere in the PDF ends the same way. Otherwise
  the field stays blank.
- **Never used as the customer's contact:** partner, POSP, agent and branch
  numbers; insurer helpdesk emails (`customersupport@…`, `careforyou@…`);
  landlines and toll-free numbers.
- **Mobile labels:** Mobile, Mob No, Tel No, Telephone, Phone, Cell and
  Contact No are all recognised.
- **Third-party motor policies** ("Liability Only") have no IDV. The form
  says so instead of leaving the field looking broken.
- `(₹)` rendered as `(1)` in some PDFs is treated as the rupee sign, not a
  number.

Tested against Go Digit (two-wheeler), Bajaj General (private car) and ICICI
Lombard (health) policy layouts.

## Project structure

```
lib/
  main.dart                         Hive init, GetMaterialApp
  models/policy.dart                Policy model + hand-written Hive adapter
  services/pdf_text_service.dart    Layout-aware PDF text extraction
  services/ocr_service.dart         PDF page rendering + ML Kit OCR
  services/policy_parser.dart       Field identification (regex + rules)
  controllers/policy_controller.dart  Pipeline, form state, save/edit/delete
  views/home_view.dart              Saved policies list
  views/policy_form_view.dart       Upload card + review form
test/
  widget_test.dart                  Parser tests (sample text, no real customer data)
```

## Requirements

- Flutter 3.50+ (stable)
- Android `minSdk 24`, iOS deployment target 15.5 (needed by ML Kit)

## Run

```bash
flutter pub get
flutter run
```

## Test

```bash
flutter test
flutter analyze
```

If the iOS build fails with "already exists in file system" while fetching
Swift packages, delete the partly downloaded packages and build again:

```bash
rm -rf build/ios/SourcePackages
```

## Privacy

Policy PDFs contain customer personal data. They are never committed:
`*.pdf` is in `.gitignore`, and the tests use made-up names and numbers.
