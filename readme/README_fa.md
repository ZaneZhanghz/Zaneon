<div align="center">

<h1>Zaneon</h1>

> **Zaneon is a fork of [Bettbox](https://github.com/appshubcc/Bettbox) (GPL-3.0)**, itself based on [FlClash](https://github.com/chen08209/FlClash) and powered by the [Mihomo](https://github.com/MetaCubeX/mihomo) core. All credit for the underlying work goes to the upstream projects; see [Acknowledgments](#acknowledgments).

<p><strong>Another Better Network Toolbox</strong> — ابزار سبک و پرسرعت چندسکویی مسیریابی شبکه و اشکال‌زدایی DNS مبتنی بر Mihomo</p>

<p>
  <a href="https://github.com/ZaneZhanghz/Zaneon/releases/latest"><img src="https://img.shields.io/github/v/release/ZaneZhanghz/Zaneon?style=flat-square&label=Release&labelColor=1f2328&color=238636" alt="Latest Release" /></a>
  <a href="https://github.com/MetaCubeX/mihomo/releases/latest"><img src="https://img.shields.io/github/v/release/MetaCubeX/mihomo?style=flat-square&label=Mihomo&labelColor=1f2328&color=6e40c9" alt="Mihomo Core" /></a>
</p>

<p>
  <a href="#features">ویژگی‌ها</a> &nbsp;·&nbsp;
  <a href="#download">دانلود</a> &nbsp;·&nbsp;
  <a href="#faq">پرسش‌های متداول</a> &nbsp;·&nbsp;
  <a href="#developer-guide">راهنمای توسعه‌دهندگان</a> &nbsp;·&nbsp;
  <a href="#support-and-recommendations">حمایت و پیشنهادها</a> &nbsp;·&nbsp;
  <a href="#acknowledgments">قدردانی</a>
</p>

<p>
  <sub>
    <a href="../README.md">简体中文</a> &nbsp;/&nbsp;
    <a href="README_en.md">English</a> &nbsp;/&nbsp;
    <a href="README_ru.md">Русский</a> &nbsp;/&nbsp;
    <strong>فارسی</strong> &nbsp;/&nbsp;
    <a href="README_ja.md">日本語</a> &nbsp;/&nbsp;
    <a href="README_ko.md">한국어</a>
  </sub>
</p>

<br />

<img src="../snapshots/home.jpg" alt="پیش‌نمایش Zaneon در دسکتاپ و موبایل" width="100%" />

</div>

<br />

<a id="features"></a>
## ویژگی‌های کلیدی

<table>
  <tr>
    <td width="50%" valign="top" dir="rtl">
      <p><strong>عملکرد پایدار و آماده استفاده</strong></p>
      <ul>
        <li>مدیریت کامل مجوزها، حالت TUN و مسیریابی مدیریت‌شده به‌صورت پیش‌فرض؛ بلافاصله پس از نصب آماده استفاده است</li>
        <li>بهینه‌سازی عمیق حافظه و مصرف باتری: شروع سرد بومی، سازگاری با Doze و شروع/توقف هوشمند در موبایل؛ مصرف پایین منابع در پس‌زمینه در دسکتاپ</li>
        <li>پردازش و اعتبارسنجی پیکربندی در سمت هسته بدون مسدود کردن رابط کاربری، همراه با تحمل خطا در شرایط سخت شبکه و اعتبارسنجی دوگانه برای اجرای پایدار طولانی‌مدت</li>
      </ul>
    </td>
    <td width="50%" valign="top" dir="rtl">
      <p><strong>همگام‌سازی چنددستگاهی و شخصی‌سازی کامل</strong></p>
      <ul>
        <li>پشتیبان‌گیری و همگام‌سازی رمزنگاری‌شده با WebDAV، ادغام چند پروفایل و ویرایش بصری تنظیمات، نودها و قوانین با اعمال فوری</li>
        <li>ویجت‌های ماژولار صفحه اصلی با چیدمان پویا، کنترل گروه‌های پروکسی از سینی سیستم در همه سکوها و کلیدهای میانبر سراسری</li>
        <li>رنگ‌بندی پویا Material 3، حالت تمام‌مشکی، پس‌زمینه دلخواه، سفارشی‌سازی آیکون و عنوان و انیمیشن‌های متنوع تست سرعت</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top" dir="rtl">
      <p><strong>ابزارهای جامع و توسعه با اسکریپت</strong></p>
      <ul>
        <li>نخستین جست‌وجوی قوانین اختصاصی داخلی، به‌همراه تست استریم، تست سرعت، ردیابی DNS، عیب‌یابی مسیر، بررسی STUN/NAT، iPerf3 و موارد دیگر</li>
        <li>ویرایشگر پرسرعت <code>Code_forge</code> و موتور اسکریپت پرسرعت مبتنی بر Rust برای مدیریت روان فایل‌های پیکربندی حجیم</li>
        <li>امکان <a href="#script-ui">اتصال خودکار اسکریپت‌های جاوااسکریپت به کلیدهای گرافیکی</a>؛ هم شخصی‌سازی پیشرفته و هم سهولت استفاده</li>
      </ul>
    </td>
    <td width="50%" valign="top" dir="rtl">
      <p><strong>اکوسیستم سکوها و امنیت قابل ممیزی</strong></p>
      <ul>
        <li>پشتیبانی بومی ARM64 در دسکتاپ، نسخه <code>Compatible</code> برای پردازنده‌های قدیمی‌تر و سازگاری کامل با Android TV همراه با ورود با کد QR</li>
        <li>همگام با شاخه اصلی هسته Mihomo و پشتیبانی از رمزنگاری Age؛ حداقل مجوزها در همه سکوها، بدون تبلیغات و بدون جمع‌آوری داده در پس‌زمینه</li>
      </ul>
    </td>
  </tr>
</table>

<br />

<a id="download"></a>
## دانلود و نصب

آخرین نسخه مناسب سیستم‌عامل خود را از **[GitHub Releases](https://github.com/ZaneZhanghz/Zaneon/releases/latest)** دریافت کنید:

| پلتفرم | حداقل سیستم موردنیاز | معماری / نسخه | توضیحات |
| :--- | :--- | :--- | :--- |
| **Windows** | Windows 8.1+ | `x64` / `arm64` | مدیریت خودکار دسترسی مدیر |
| **macOS** | macOS 12.0+ | `Apple Silicon` / `Intel` | فایل نصبی `.dmg` |
| **Linux** | Kernel 5.4+ | `x64` / `arm64` | نسخه استاندارد و `Compatible` برای CPUهای قدیمی |
| **Android** | Android 7.0+ | `ARMv8` / `ARMv7` / `x86_64` / `Universal` | برای دستگاه‌های جدید `ARMv8` پیشنهاد می‌شود |
| **Android TV** | Android 7.0+ | `ARMv8` / `ARMv7` (32-bit) | سازگار کامل با کنترل تلویزیون |
| **HarmonyOS NEXT** | — | فایل APK اندروید | اجرای پایدار از طریق [Droiton](https://harmonyos.cool/android-app) |


<br />

<a id="faq"></a>
## پرسش‌های متداول

<details>
<summary><strong>نسخه‌های Compatible سخت‌افزار قدیمی و محیط اجرای اندروید</strong></summary>
<br />

- **Android**: نیازمند Android 7.0+ است؛ برای جلوگیری از بسته شدن در پس‌زمینه، مجوزهای پس‌زمینه کافی اعطا کنید
- **سخت‌افزار قدیمی دسکتاپ**: اگر پردازنده شما از دستورالعمل‌های جدیدتر پشتیبانی نمی‌کند، نسخه `Compatible` متناسب را دریافت کنید
- **امنیت و حریم خصوصی**: کاملاً متن‌باز و شفاف، ساخت خودکار در CI/CD، بدون هیچ‌گونه جمع‌آوری داده

</details>

<details>
<summary><strong>مجوزهای دسکتاپ و کارت شبکه مجازی TUN</strong></summary>
<br />

- **Windows**: نصاب مجوزهای مدیر را به‌طور خودکار تنظیم می‌کند و در استفاده روزمره نیازی به تأیید مجدد نیست
- **macOS / Linux**: هنگام فعال‌سازی حالت TUN، رمز عبور سیستم را در پنجره بازشده وارد کنید
- **رفع خطا**: در صورت بروز خطا، ابتدا از عدم تداخل پورت با سایر ابزارهای پراکسی مطمئن شوید و هنگام ثبت Issue لاگ Debug را ضمیمه کنید

</details>

<details>
<summary><strong>رفع مسدودیت امنیتی اولین اجرا در macOS</strong></summary>
<br />

فایل `.dmg` متناسب با پردازنده (Intel / Apple Silicon) را دانلود کرده و Zaneon را به پوشه `Applications` منتقل کنید

از آنجا که [گواهی تجاری توسعه‌دهنده اپل هنوز خریداری نشده است](https://support.apple.com/en-us/102445)، برای اجرای اول یکی از دو روش زیر را انجام دهید:

1. **پیشنهادی**: در `Finder → Applications` روی **Zaneon راست‌کلیک کرده و Open را بزنید** و در پنجره تأیید مجدداً **Open** را انتخاب کنید
2. **جایگزین**: در صورت مسدود شدن، به `System Settings → Privacy & Security` بروید و کنار Zaneon گزینه **Open Anyway** را بزنید

هنگام اولین فعال‌سازی TUN، رمز سیستم را برای ایجاد رابط شبکه مجازی وارد کنید

</details>

<details>
<summary><strong>خطا در وارد کردن اشتراک و عیب‌یابی نودها</strong></summary>
<br />

- در صورت خطا در وارد کردن، ابتدا لینک اشتراک را در پنل ارائه‌دهنده بازنشانی کرده و دوباره امتحان کنید
- در صورت ادامه مشکل، فرمت پیکربندی را با ارائه‌دهنده بررسی کنید و اگر مشکل از کلاینت بود، Issue ثبت کنید

</details>

<br />

<a id="developer-guide"></a>
## راهنمای توسعه‌دهندگان

<details>
<summary><strong>ساخت از سورس‌کد (نمونه Windows)</strong></summary>
<br />

- **سیستم‌عامل**: Windows 10 و بالاتر
- **پیش‌نیازها**: `Git`، `Visual Studio`، `Flutter 3.47.x`، `Golang`، `Inno Setup`، `Rust`

```bash
# دریافت وابستگی‌ها
flutter pub get

# ساخت تنها هسته Core
dart .\setup.dart windows --arch amd64 --out core

# ساخت برنامه کامل (افزودن --compatible برای نسخه سازگار)
dart .\setup.dart windows --arch amd64 --out app --compatible
```

خروجی نهایی در پوشه `dist/` ذخیره می‌شود

</details>

<a id="script-ui"></a>
<details>
<summary><strong>اتصال اسکریپت‌های سفارشی به رابط کاربری</strong></summary>
<br />

Zaneon از اتصال مستقیم اسکریپت‌های جاوااسکریپت به کلیدهای گرافیکی پشتیبانی می‌کند. برای نمونه مانند [MyClash](https://github.com/AIsouler/MyClash) از AIsouler، عبارت زیر را در ابتدای اسکریپت قرار دهید:

```js
const Compatible_With_Bettbox = { ruleOptionsEnable: true }; // legacy marker name, kept for script compatibility
```

اگر کلیدها شامل گروه‌های سیاست و سایر گزینه‌ها هستند، نام گروه‌ها را با `policyGroupOptions` مشخص کنید تا بقیه گزینه‌ها به‌طور خودکار در زیرمنوی «تنظیمات دیگر» دسته‌بندی شوند:

```js
const Compatible_With_Bettbox = {
  ruleOptionsEnable: true,
  // باید دقیقاً با کلیدهای تعریف‌شده در ruleOptionsEnable مطابقت داشته باشد
  policyGroupOptions: ['🚀 节点选择', '🛑 广告拦截'],
};
```

</details>

<br />

<a id="support-and-recommendations"></a>
## حمایت و پیشنهادها

Zaneon is developed in the open at [github.com/ZaneZhanghz/Zaneon](https://github.com/ZaneZhanghz/Zaneon). Bug reports and feature requests are welcome in [Issues](https://github.com/ZaneZhanghz/Zaneon/issues). Zaneon carries no affiliate/referral links and no donation addresses; any such links in older copies belong to upstream Bettbox.

<br />

<a id="acknowledgments"></a>
## قدردانی


- **[Bettbox](https://github.com/appshubcc/Bettbox)**: Zaneon is a fork of Bettbox, licensed under GPL-3.0 — sincere thanks to the Bettbox authors and contributors
- **[FlClash](https://github.com/chen08209/FlClash)**: این پروژه بر پایه پروژه ارزشمند FlClash شکل گرفته است؛ با احترام به تلاش‌های پیشگامانه نویسنده اصلی
- **[Mihomo](https://github.com/MetaCubeX/mihomo)**: هسته قدرتمند و منعطف
- **[Contributors](https://github.com/ZaneZhanghz/Zaneon/graphs/contributors)**: سپاس از تمام همراهانی که در کدنویسی، گزارش باگ و رشد جامعه مشارکت دارند

همچنین با قدردانی از الهام‌بخشی پروژه‌های متن‌باز: [Zashboard](https://github.com/Zephyruso/zashboard)، [CMFA](https://github.com/MetaCubeX/ClashMetaForAndroid)، [Sparkle](https://github.com/xishang0128/sparkle)، [SFA](https://github.com/SagerNet/sing-box-for-android)، [HUSI](https://github.com/xchacha20-poly1305/husi)، [V2rayN](https://github.com/2dust/v2rayN)، [Bett-rules](https://github.com/appshubcc/bett-rules)

<br />

## Star History

<p align="center">
  <a href="https://www.star-history.com/?repos=ZaneZhanghz%2FZaneon&type=timeline&legend=top-left">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&theme=dark&legend=top-left" />
      <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
      <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=ZaneZhanghz/Zaneon&type=date&legend=top-left" />
    </picture>
  </a>
</p>

## مجوز انتشار

این پروژه تحت مجوز [GPL-3.0 License](../LICENSE) منتشر شده است
