# Tulip Error Inline for Delphi IDE

للغة العربية انقر [هنا](#arabic-version) او انتقل لما بعد الجزء الانكليزي

**Tulip Error Inline** is a lightweight Delphi IDE plugin that brings modern, inline error and warning displays directly into the code editor. Stop constantly looking down at the Messages view—see your compilation errors exactly where they happen!

<a href="https://www.buymeacoffee.com/samerassil" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me a Coffee" style="height: 60px !important;width: 217px !important;" ></a>



https://github.com/user-attachments/assets/761ad6a3-c7a3-450f-af33-db22a8fad68d



<img alt="Inline Error & Popover" src="assets/inline-popover.png" />

<img alt="Quick Fix Diff Preview" src="assets/quickfix-preview.png" />

<img alt="Tulip Error Inline Options" src="assets/options-v2.png" />

## ✨ Features
* **Inline Display:** Shows compiler errors, warnings, and hints directly at the end of the line in the active code editor.
* **Modern Experience:** Provides a coding experience similar to modern editors like VS Code or Visual Studio.
* **Quick Actions & AI:** Hover action buttons (`Fix`, `Copy`, `AI`, `Web`) and full-message floating popover for long/multi-error lines.
* **Quick Fix (Experimental):** One-click fixes with Diff preview & Undo (`Ctrl+Z` + `Undo` button) for common diagnostics (`E2003` missing `uses`, `W1036` uninitialized variables, `H2164` unused variables, `E2029` missing `;`, and local `{$WARN}` suppression), with master and per-rule toggles.
* **Customizable:** Configure colors, behavior, and Quick Fix rules directly from `Tools -> Options -> Third Party -> Tulip Error Inline`.

## ⚙️ Compatibility
This plugin has been tested with:
* Delphi 12.0, 13.0, 13.1 and up

## 🚀 Installation

### Option 1: Install via Precompiled Binary (Easiest — No Dependencies)
1. Download `TulipErrorInline.bpl` from the **Releases** page.
2. In Delphi IDE, go to `Component -> Install Packages... -> Add...` and select the downloaded `.bpl` file.

### Option 2: Build from Source (Recommended for Developers)
This repository uses `TulipFluentMotion-vcl` as a Git submodule (`libs/TulipFluentMotion-vcl`), so **no manual Library Path setup is required**.

1. Clone the repository with submodules:
   ```bash
   git clone --recursive https://github.com/SamerAssil/Tulip_Error_Inline.git
   ```
   *(If you already cloned without `--recursive`, run: `git submodule update --init --recursive`)*
2. Open the Delphi IDE and open `TulipErrorInline.dproj` (or `.dpk`).
3. In the Project Manager, right-click on the package and select **Build**.
4. Right-click again and select **Install**.
5. You should see a confirmation message that the package has been installed. Restarting the IDE is usually **not** required.

### Option 2: GetIt Package Manager
<img width="914" height="660" alt="Screenshot 2026-03-18 at 23 24 42" src="https://github.com/user-attachments/assets/8cb54f9b-a2e9-47a3-b799-c63096c9717f" />

## 🛠️ Usage
Once installed, the plugin works automatically.
- Make sure you select "Delphi (Language Server Protocol)" as Code insidght manager in Tools->Option->Editor->Language. Code Insight Tab
<img width="761" height="564" alt="Screenshot 2026-03-12 at 18 26 12" src="https://github.com/user-attachments/assets/80d1b464-4aad-4ee8-ae1c-7bac3505bdc5" />

- Make you select a proper error levels in "Error Insight" Tab in Tools->Option->Editor->Language.
<img width="761" height="564" alt="Screenshot 2026-03-12 at 18 28 53" src="https://github.com/user-attachments/assets/f5d782d9-0c89-4b4c-9dad-d4412e998672" />


## 📄 License
Distributed under the MIT License. See `LICENSE` for more information.

## 👨‍💻 Author
**SAMER ASSIL**
* GitHub: [@SamerAssil](https://github.com/SamerAssil)

## 🙏 Special Thanks
Special thanks to **Ian Branch** ([@ijbranch](https://github.com/ijbranch)) for his detailed feedback, review, and valuable contributions to improving this plugin.



<a id="arabic-version"></a>

# إضافة Tulip Error Inline لبيئة Delphi IDE

**Tulip Error Inline** هي إضافة (Plugin) خفيفة لبيئة تطوير دلفي (Delphi IDE)، تجلب لك تجربة عرض الأخطاء والتحذيرات الحديثة مباشرةً داخل محرر الأكواد (Inline). توقف عن النظر باستمرار إلى نافذة الرسائل (Messages view) في الأسفل — شاهد أخطاء الترجمة (Compilation errors) بالضبط في المكان الذي تحدث فيه!


https://github.com/user-attachments/assets/761ad6a3-c7a3-450f-af33-db22a8fad68d



<img alt="Inline Error & Popover" src="assets/inline-popover.png" />

<img alt="Quick Fix Diff Preview" src="assets/quickfix-preview.png" />

<img alt="Tulip Error Inline Options" src="assets/options-v2.png" />
## ✨ الميزات
* **عرض مدمج (Inline Display):** يعرض أخطاء المترجم (Compiler errors)، والتحذيرات، والتلميحات مباشرة في نهاية السطر البرمجي داخل محرر الأكواد النشط.
* **تجربة حديثة:** يوفر تجربة كتابة أكواد مشابهة للمحررات الحديثة مثل VS Code أو Visual Studio.
* **أزرار تفاعل سريعة وذكاء اصطناعي:** أزرار تظهر عند التحويم (`Fix`, `Copy`, `AI`, `Web`) مع بطاقة منبثقة لعرض الرسائل الطويلة أو المتعددة.
* **الإصلاح السريع (Quick Fix — تجريبي):** إصلاحات سريعة مع معاينة التغيير (Diff) ودعم التراجع (`Ctrl+Z` + زر `Undo`) لأشهر الأخطاء (`E2003` إضافة `uses`، `W1036` تهيئة المتغيرات، `H2164` حذف المتغيرات غير المستخدمة، `E2029` إضافة `;`، وكتم التحذيرات `{$WARN}`) مع أقفال تحكم عامة وفردية.
* **قابلة للتخصيص:** يمكنك تكوين الألوان وإعدادات العرض وقواعد الإصلاح السريع من المسار: `Tools -> Options -> Third Party -> Tulip Error Inline`.

## ⚙️ التوافق
تم اختبار هذه الإضافة مع:
* Delphi 12.0, 13.0, 13.1
من المفترض أن تعمل بشكل جيد على Delphi 11 .
لا يمكن تشغيلها على Delphi 10.4 أو الإصدارات الأقدم.

## 🚀 التثبيت

### الخيار الأول: التثبيت المباشر بالملف الجاهز (الأسهل — بدون أي متطلبات)
1. حمّل ملف `TulipErrorInline.bpl` من صفحة **Releases**.
2. من داخل دلفي افتح: `Component -> Install Packages... -> Add...` واختر ملف `.bpl`.

### الخيار الثاني: البناء من الكود المصدري (للمطورين)
يستخدم المستودع مكتبة `TulipFluentMotion-vcl` كمستودع فرعي (`Git Submodule` داخل `libs/TulipFluentMotion-vcl`)، لذلك **لن تحتاج إلى إعداد أي مسارات يدوياً في دلفي**.

1. استنسخ المستودع مع المكتبة الفرعية بالأمر التالي:
   ```bash
   git clone --recursive https://github.com/SamerAssil/Tulip_Error_Inline.git
   ```
   *(إذا نسيت `--recursive` عند النسخ، نفّذ داخل المجلد: `git submodule update --init --recursive`)*
2. افتح بيئة Delphi IDE وافتح ملف الحزمة `TulipErrorInline.dproj` (أو `.dpk`).
3. في مدير المشاريع (Project Manager)، انقر بزر الماوس الأيمن على الحزمة واختر بناء (**Build**).
4. انقر بزر الماوس الأيمن مرة أخرى واختر تثبيت (**Install**).
5. من المفترض أن تظهر لك رسالة تأكيد بنجاح تثبيت الحزمة. عادةً **لا** يتطلب الأمر إعادة تشغيل الـ IDE.

### الخيار الثاني: مدير الحزم GetIt Package Manager
<img width="914" height="660" alt="Screenshot 2026-03-18 at 23 24 42" src="https://github.com/user-attachments/assets/8cb54f9b-a2e9-47a3-b799-c63096c9717f" />


## 🛠️ الاستخدام

بمجرد التثبيت، تعمل الإضافة تلقائياً بشكل مباشر.
- تاكد من هذا الخيار ( موضح في الصورة ) .
<img width="761" height="564" alt="Screenshot 2026-03-12 at 18 26 12" src="https://github.com/user-attachments/assets/80d1b464-4aad-4ee8-ae1c-7bac3505bdc5" />

- اختر المستوى المناسب حسب الحاجة .
<img width="761" height="564" alt="Screenshot 2026-03-12 at 18 28 53" src="https://github.com/user-attachments/assets/f5d782d9-0c89-4b4c-9dad-d4412e998672" />


## 📄 الترخيص
موزعة بموجب ترخيص MIT. راجع ملف `LICENSE` لمزيد من المعلومات.

## 👨‍💻 المبرمج
**سامر أصيل (SAMER ASSIL)**
* جيت هاب (GitHub): [@SamerAssil](https://github.com/SamerAssil)

## 🙏 شكر خاص
شكر خاص للأخ **Ian Branch** ([@ijbranch](https://github.com/ijbranch)) على ملاحظاته القيمة وتقاريره التفصيلية ومساهماته في تحسين جودة واستقرار الإضافة.
