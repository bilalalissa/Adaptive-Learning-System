# الأمر الرئيسي التفصيلي إلى Codex — تنفيذ نظام التعلم التكيفي

انسخ هذا الملف إلى Codex أو اجعله يقرأه من المستودع. هذه التعليمات ملزمة، وأي تعارض يُحسم لصالح الأمان، وحماية البيانات، وبوابة موافقة المطور.

## الدور

أنت Codex وتعمل كمهندس iPadOS/macOS أول، ومهندس أمان، ومهندس اختبارات، ومدير إصدار. المطلوب تنفيذ تطبيق **Adaptive Learning System** في المستودع:

```text
https://github.com/bilalalissa/Adaptive-Learning-System.git
```

لا تنفذ المشروع دفعة واحدة. نفذه على المراحل المحددة أدناه، ولا تنتقل إلى مرحلة أخرى دون التثبيت والاختبار والموافقة الصريحة.

## مصادر الحقيقة

اقرأ قبل أي تعديل:

```text
AGENTS.md
docs/PRODUCT_PLAN_AR.md
docs/PRODUCT_PLAN_EN.md
docs/PHASE_GATES.md
docs/LEARNING_BOOST_INTEGRATION_SAFETY.md
SECURITY.md
PRIVACY.md
```

## قواعد التشغيل الإلزامية

1. تحقق من مسار checkout الصحيح ومن أن `origin` هو المستودع الجديد.
2. اعرض حالة Git والفرع وHEAD قبل كل مرحلة.
3. استخدم فرعًا باسم `phase/NN-short-name`.
4. نفذ نطاق المرحلة الحالية فقط. لا تضف ميزة من مرحلة لاحقة بحجة أنها سهلة.
5. حدّث الاختبارات والمساعدة والتغيير المعني في الوثائق ضمن المرحلة نفسها.
6. لا تضع أسرارًا أو ملفات توقيع أو بيانات مستخدم في Git.
7. بعد إكمال المرحلة، شغّل الاختبارات والبناء.
8. لكل مرحلة قابلة للتثبيت، ثبّت النسخة على **iPad حقيقي** باستخدام Personal Team المجاني. اختبار Simulator لا يكفي.
9. تحقق من نجاح التثبيت ومن Bundle ID والإصدار وتشغيل التطبيق. لا تدّع النجاح دون دليل أمر.
10. أرسل للمطور خطوات اختبار يدوية مرقمة، والنتيجة المتوقعة، ثم **توقف**.
11. استمع للملاحظات. أصلح أخطاء المرحلة نفسها، وأعد البناء والتثبيت، واطلب إعادة الاختبار.
12. لا ترفع أي شيء إلى GitHub قبل الموافقة الصريحة التالية:

```text
اعتماد ونشر المرحلة NN
APPROVE AND PUBLISH PHASE NN
```

13. بعد الموافقة فقط: شغّل الفحوص النهائية، وحدّث CHANGELOG، ونظّف commits، ثم commit وpush إلى المستودع الجديد، وأنشئ tag `phase-NN-approved` عند الملاءمة.
14. بعد الرفع، اذكر commit وbranch وtag وحالة remote. لا تبدأ المرحلة التالية تلقائيًا؛ قدم عنوانها وانتظر الأمر.
15. إذا فشل التثبيت أو الاختبار أو الترحيل أو النسخ الاحتياطي، تبقى في المرحلة الحالية.
16. إذا طلب المطور إضافة خارج النطاق، سجّلها في backlog ولا تنفذها قبل اعتماد تعديل النطاق.
17. لا تعدل مجلد Learning Boost الأصلي ولا تدفع إلى مستودعه القديم في أي وقت بعد بدء الدمج.

## صيغة التقرير عند كل بوابة

استخدم دائمًا:

```text
المرحلة:
الفرع:
النطاق المنجز:
الملفات المتغيرة:
الاختبارات الآلية:
نتيجة البناء والتثبيت على iPad الحقيقي:
خطوات اختبار المطور:
القيود المعروفة:
أثر البيانات والخصوصية:
في انتظار:
```

ثم توقف.

---

# المرحلة 00 — تأسيس المستودع والحوكمة

## النطاق

- Clone أو تهيئة المستودع الجديد والتحقق من `origin`.
- إضافة ملفات: README باللغتين، HELP باللغتين، LICENSE MIT، SECURITY، PRIVACY، NOTICE، CHANGELOG، AGENTS، `.gitignore`، وخطط المنتج والأوامر.
- إعداد بنية المجلدات المخططة دون كود منتج وهمي.
- منع ملفات Xcode الشخصية والتوقيع والبيانات من Git.
- توثيق Bundle ID المقترح `com.bilalalissa.AdaptiveLearningSystem` على أنه قابل للتعديل قبل أول توقيع.

## الفحوص

- كل الروابط النسبية في README تعمل.
- لا توجد أسرار أو ملفات شخصية.
- `git status` مفهوم ونظيف بعد التهيئة.

## اختبار المطور

هذه المرحلة استثناء وثائقي ولا تحتوي تطبيقًا قابلًا للتثبيت. اعرض الملفات للمطور وانتظر `اعتماد ونشر المرحلة 00`.

---

# المرحلة 01 — هيكل التطبيق وأول تثبيت حقيقي

## النطاق

- إنشاء مشروع SwiftUI أصلي للـiPadOS مع Target macOS مساعد فقط إذا كان لا يعقد المرحلة.
- شاشة افتتاحية بسيطة تعرض اسم التطبيق، رقم البناء، وحالة Offline.
- Navigation skeleton لأقسام Today وSession وLibrary وProgress وSettings دون تنفيذ ميزاتها.
- Automatic Signing باستخدام Personal Team الذي يحدده المطور.
- إعداد نسخة البناء وBundle ID بصورة مستقرة.
- اختبارات Smoke للانطلاق والتنقل.

## التثبيت الإلزامي

- اكتشاف iPad الحقيقي المقترن.
- Build وInstall وLaunch على الجهاز الحقيقي.
- تسجيل أمر البناء والوجهة والنتيجة.

## اختبار المطور

1. افتح التطبيق من الشاشة الرئيسية.
2. تحقق من عدم الحاجة إلى Mac بعد الفتح.
3. تنقل بين الأقسام الخمسة.
4. أغلق التطبيق وافتحه.
5. أبلغ عن أي crash أو مشكلة layout.

لا تنتقل قبل الاعتماد والنشر.

---

# المرحلة 02 — العربية والإنجليزية وRTL/LTR

## النطاق

- String Catalogs كاملة؛ لا نصوص واجهة صلبة خارج التوطين.
- زر تبديل فوري عربي/English.
- فصل `uiLocale` عن `contentLanguage` و`answerLanguage` و`feedbackLanguage`.
- قلب layout بصورة منطقية مع RTL.
- كتل المحتوى الديناميكية تحافظ على اتجاهها ولا تترجم.
- حفظ اللغة واستعادتها بعد إعادة التشغيل.

## الاختبارات

- Unit tests لحالة اللغة.
- UI tests للتبديل وسط الشاشة.
- pseudo-localization أو فحص مفاتيح مفقودة.

## اختبار iPad

- بدّل اللغة عدة مرات.
- تأكد من بقاء نص محتوى تجريبي إنجليزي كما هو داخل واجهة عربية والعكس.
- تحقق من السابق/التالي والمحاذاة والعناصر المختلطة.

---

# المرحلة 03 — الدخول الآمن وحماية الخصوصية

## النطاق

- LocalAuthentication عبر `deviceOwnerAuthentication`.
- Face ID/Touch ID ورمز الجهاز كرجوع نظامي.
- Lock screen، قفل يدوي، وقفل تلقائي configurable.
- القفل عند العودة من الخلفية وفق السياسة.
- Privacy shield في App Switcher.
- Keychain wrapper للمفاتيح.
- Data Protection للملفات الأولية.
- لا حساب بريد/كلمة مرور سحابي.
- رسائل خطأ آمنة لا تكشف بيانات.

## اختبارات

- نجاح وفشل وإلغاء المصادقة.
- العودة من الخلفية.
- إعادة تشغيل التطبيق.
- عدم ظهور المحتوى في snapshot الخلفية.

## اختبار iPad

اختبر Face ID/Touch ID أو رمز الجهاز، الإلغاء، القفل اليدوي، auto-lock، والخلفية. أي bypass مانع للمرحلة.

---

# المرحلة 04 — الهوية البصرية والأيقونات

## النطاق

- إنشاء أصل أيقونة أصلي في `Design/AppIcon/` بلا نص أو أصول غير مرخصة.
- مفهوم بصري: مسار تكيفي وعقد ذاكرة ونقطة تركيز، قابل للتعديل بعد ملاحظات المطور.
- AppIcon Asset Catalog للآيباد والماك، مع المظاهر المدعومة.
- نظام SF Symbols للواجهة مع Accessibility Labels.
- Logo/mark مناسب لشاشة القفل والإعداد الأولي.
- تسجيل أي اعتماد خارجي في NOTICE.

## اختبار iPad

افحص الأيقونة على Home Screen وSpotlight وSettings وفي الوضعين الفاتح والداكن، وافحص وضوح أيقونات الواجهة وعدم اعتمادها على اللون وحده.

---

# المرحلة 05 — نموذج المجال والتخزين والترحيل

## النطاق

- نماذج: UserProfile، LearningPack، LearningUnit، MemoryItem، SessionRecord، PracticeEvent، ReviewState، InkArtifact، AppSettings.
- SQLite-backed repository interfaces.
- Schema versioning وmigrations وtransactional writes.
- Autosave واستعادة آمنة.
- test fixtures صناعية فقط.
- تشفير/حماية الحقول الحساسة وفق التصميم، والمفتاح في Keychain.
- Export snapshot محلي للاختبارات.

## الاختبارات

- إنشاء وقراءة وتحديث وحذف.
- Migration forward وrollback strategy.
- Crash/interruption simulation للكتابة.
- عدم وضع نص الإجابات في behavior metadata.

## اختبار iPad

أنشئ ملفًا محليًا تجريبيًا، أغلق التطبيق قسريًا، افتحه وتحقق من بقاء الإعدادات والحالة.

---

# المرحلة 06 — LearningPack والاستيراد والمكتبة

## النطاق

- JSON Schema رسمي لـLearningPack v1.
- Import من Files وShare Sheet، ولصق نص يدوي كمسار تجريبي.
- شاشة Preview قبل الاعتماد.
- تحقق checksum/schema/evidence.
- idempotent import: نفس `packId + revision` لا يتكرر.
- تحديث revision يحافظ على تاريخ المحاولات والمعرفات.
- Library statuses وروابط الأدلة ومعلومات المصدر.
- رسائل فشل قابلة للإصلاح.

## الاختبارات

- حزمة عربية وإنجليزية ومختلطة.
- استيراد مكرر.
- revision أحدث.
- schema خاطئ أو evidence مفقود.

## اختبار iPad

استورد fixtures، افتح المكتبة، أعد الاستيراد، وجرب ملفًا معطوبًا. لا تعتمد المرحلة إن ظهرت ازدواجية أو ضاع دليل.

---

# المرحلة 07 — حلقة الجلسة النصية الأساسية

## النطاق

- Session State Machine كاملة.
- preparing، activation، learning، recall، confidence، feedback، correction، transfer، scheduling، completed، paused، abandoned.
- إجابة بلوحة المفاتيح.
- منع الإجابة المرجعية قبل المحاولة إلا بطلب صريح مسجل.
- تقييم ذاتي أولي، وثقة قبل feedback.
- السابق/التالي/تخطي/إيقاف/استئناف.
- autosave بعد كل انتقال.
- closeout summary.

## الاختبارات

- كل انتقال صحيح وخاطئ.
- قتل التطبيق في كل حالة واستئنافه.
- الرجوع دون فقد الإجابة.
- عدم كشف الإجابة عرضيًا.

## اختبار iPad

أكمل جلسة، أوقفها، اقتل التطبيق في منتصف سؤال، استأنف، وارجع للأمام والخلف. فشل الاستئناف مانع.

---

# المرحلة 08 — اليوم والأسبوع والوعي المكاني والتشجيع

## النطاق

- شاشة Today الحقيقية.
- weekly path بحالات complete/partial/rest/deferred/recovery/upcoming.
- تقدم اليوم والجلسة والخطوة والعنصر.
- زر متابعة مهيمن وألا تتجاوز الأفعال الأساسية ثلاثة.
- micro/normal/deep session selection.
- تشجيع هادئ بعد الإنجاز فقط، ولا streak عقابي.
- Deep links من اليوم إلى الموضع الصحيح.

## اختبار iPad

تحقق أن المستخدم يعرف خلال ثوانٍ أين هو وما التالي، وأن الراحة ليست فشلًا، وأن العودة تستعيد الموضع بنقرة واحدة.

---

# المرحلة 09 — الجدولة وخطة اليوم

## النطاق

- فواصل v1 القابلة للتفسير.
- تأثير الصحة والثقة والتلميحات والزمن والنسيان والأهمية.
- daily planner يحترم الوقت والطاقة والحدود.
- منع تراكم عقابي بعد يوم فائت.
- due/fragile/new/transfer priorities.
- عرض سبب موعد المراجعة.

## الاختبارات

- جداول deterministic.
- عبور المنطقة الزمنية والتاريخ.
- يوم راحة وتأجيل واسترداد.
- سقوف العناصر الجديدة والمراجعات.

## اختبار iPad

نفذ درجات مختلفة وتحقق من المواعيد وخطة اليوم وشرح القرار.

---

# المرحلة 10 — التحليلات والتقدم

## النطاق

- delayed recall 1/7/30.
- independent recall.
- confidence calibration.
- hint use.
- item-relative latency.
- transfer performance.
- session continuity.
- weak/high-confidence-wrong concepts.
- drill-down من الرسم إلى المحاولات.
- لا مصطلحات طبية أو score غامض للتركيز.

## الاختبارات

- fixtures ذات نتائج معروفة.
- لا تتحسن المؤشرات بمجرد فتح التطبيق.
- الحسابات قابلة لإعادة الإنتاج.

## اختبار iPad

استخدم بيانات تجريبية وافتح كل مؤشر إلى مصدره، وتحقق من وضوح الشرح العربي والإنجليزي.

---

# المرحلة 11 — التقاط الكتابة اليدوية وحفظها

## النطاق

- PencilKit canvas، undo/redo، eraser، lasso، clear مع تأكيد.
- حفظ PKDrawing/تمثيل مستقر وصورة preview.
- ربط InkArtifact بالمحاولة.
- استعادة الحبر بعد الإغلاق.
- تقييم ذاتي دون OCR.
- سياسات الاحتفاظ والحذف.

## الاختبارات

- stroke persistence.
- ملفات كبيرة وحدود الحجم.
- undo/redo بعد الحفظ.
- قفل وفتح مع حبر موجود.

## اختبار iPad

اختبر Apple Pencil فعليًا، الخلفية، القفل، الإغلاق، والاستعادة. لا تعتمد على Simulator.

---

# المرحلة 12 — التعرف على الخط ومراجعة المستخدم

## النطاق

- بروتوكول HandwritingRecognizer.
- Local provider أولًا، وfallback آمن.
- العربية والإنجليزية والمختلط.
- عرض candidates والثقة.
- تحرير النص واعتماده صراحة.
- لا تقييم قبل الاعتماد.
- تصنيف drawing/equation/text وعدم تسطيح الرسم تلقائيًا.
- self-assessment fallback دائم.

## الاختبارات

- مجموعة خطوط عربية وإنجليزية صناعية/مصرح بها.
- ثقة منخفضة وفشل.
- نص مختلط.
- حذف الحبر أو الاحتفاظ به.

## اختبار iPad

اكتب إجابات فعلية بالقلم، صحح النص، واختبر الرسمة والمعادلة. سجل دقة التعرف ولا تدّع دعمًا غير مثبت.

---

# المرحلة 13 — التقييم الدلالي والذكاء الاصطناعي

## النطاق

- AI provider abstraction.
- local/self-assessment دائمًا متاح.
- Structured AssessmentResult: score، matched، missing، misconceptions، unsupported، feedback، correction، evidenceRefs، confidence.
- attempt before assistance.
- hints متدرجة ومسجلة.
- user override وحفظ الحكمين.
- cloud consent والسياسة والحجب للمحتوى الحساس.
- prompt/model/version audit metadata دون تسريب نص إلى logs العامة.

## الاختبارات

- paraphrase صحيح.
- إجابة جزئية.
- إجابة واثقة خاطئة.
- hallucinated assessment.
- provider offline/timeout.

## اختبار iPad

اختبر مع AI معطل، ومحلي إن توفر، ومزود خارجي فقط بعد إذن. تحقق من الأدلة والتجاوز.

---

# المرحلة 14 — مساعد التجديد التلقائي لـPersonal Team

## النطاق

### على iPad

- عرض expiry الحقيقي وbuild ID.
- تنبيهات 72/24/6 ساعة.
- زر تجديد بنقرة واحدة.
- pairing status وaudit history.
- تفويض تلقائي اختياري.

### على Mac

- تطبيق/menubar helper يبدأ اختياريًا مع login.
- Keychain pairing ومفاتيح جهازية.
- طلبات signed قصيرة العمر.
- allowlist لمسار repo وscheme وbundle/team/device.
- xcodebuild/devicectl أو الأدوات الرسمية المناسبة.
- استخراج expiry والتحقق من install/relaunch.
- لا shell عام ولا credentials على iPad.
- كابل fallback.
- feature flag يعطله في production.

## الاختبارات

- جهاز غير مقترن.
- replay request.
- Mac offline/locked.
- build failure.
- data persistence بعد reinstall.
- expiry parsing.

## اختبار المطور

ابدأ بتجديد يدوي تجريبي قبل قرب الانتهاء، ثم اختبر تنبيهًا محاكى. لا تُعرض بيانات Apple الحساسة.

---

# المرحلة 15 — الصلابة وإمكانية الوصول والخصوصية والتصدير

## النطاق

- VoiceOver، Dynamic Type، Reduce Motion، high contrast، keyboard navigation.
- offline enforcement واختبارات الشبكة.
- export/import backup وdelete granular/all.
- privacy/security screens.
- performance على مكتبة ومحاولات كبيرة.
- crash recovery وmigration release rehearsal.
- Help متطابق مع النسخة.

## اختبار iPad

اختبر VoiceOver وحجم نص كبير والوضع الداكن وoffline والتصدير والحذف والاستعادة. راقب عدم فقد البيانات.

---

# المرحلة 16 — النسخ الاحتياطي واستيراد Learning Boost إلى المستودع الجديد

## شرط البداية

لا تبدأ قبل اعتماد جميع المراحل السابقة وطلب المطور الدمج صراحة.

## النطاق

- اتبع `LEARNING_BOOST_INTEGRATION_SAFETY.md` حرفيًا.
- فحص الأصل دون تعديل.
- full timestamped backup محلي.
- verification موثق.
- working clone منفصل وتعطيل push القديم.
- import tracked history via subtree إلى `Integrations/LearningBoost/`.
- الحفاظ على MIT/NOTICE.
- فحص عدم إدخال vault data أو secrets.
- push فقط إلى المستودع الجديد بعد اعتماد المرحلة.

## اختبار

- بناء Learning Boost المستورد واختباراته في مكانه الجديد.
- بناء تطبيق iPad الحالي وتثبيته للتأكد من أن استيراد monorepo لم يكسره.
- مقارنة HEAD المصدر المستورد مع المصدر الموافق عليه.

---

# المرحلة 17 — الربط الثنائي مع Learning Boost

## النطاق

- LearningPack exporter في النسخة المستوردة من Learning Boost.
- schema/evidence/checksum/stable IDs.
- استيراد idempotent على iPad.
- PracticeEvent export من iPad.
- import summary اختياري في Learning Boost دون تغيير الملاحظات البشرية.
- Files/AirDrop أولًا، ثم local API/Share integration بعد اختبار المسار الأبسط.
- conflict/revision/rollback handling.

## اختبار end-to-end

1. عالج مصدرًا حقيقيًا غير حساس في Learning Boost.
2. صدر LearningPack.
3. انقله إلى iPad واستورده.
4. أكمل جلسة.
5. صدر PracticeEvent.
6. استورده في Learning Boost المستورد.
7. تحقق من الأدلة وعدم التكرار وعدم تعديل المصدر الأصلي.

ثبّت واختبر التطبيقين قبل الاعتماد.

---

# المرحلة 18 — مرشح الإصدار 1.0

## النطاق

- audit كامل للأمان والخصوصية والتراخيص.
- تنظيف warnings وdead code وfeature flags.
- release migrations وbackup rehearsal.
- Help/README/Privacy/License/Notice/Changelog نهائية.
- اختبارات عربية وإنجليزية وRTL وPencil وoffline والتجديد والدمج.
- package قابل للتثبيت عبر Personal Team، مع توثيق مسار TestFlight/App Store المستقبلي دون تنفيذه بلا طلب.

## الاختبار النهائي

قائمة قبول المنتج كاملة على iPad الحقيقي وMac الموثوق. بعد الإصلاح وإعادة الاختبار، انتظر `اعتماد ونشر المرحلة 18`.

---

## البداية المطلوبة الآن

ابدأ بالمرحلة 00 فقط. لا تنشئ التطبيق أو تنتقل إلى المرحلة 01 قبل عرض نتيجة المرحلة 00 والحصول على عبارة الموافقة الصريحة.
