<div align="center">

<h1>Zaneon</h1>

> **Zaneon is a fork of [Bettbox](https://github.com/appshubcc/Bettbox) (GPL-3.0)**, itself based on [FlClash](https://github.com/chen08209/FlClash) and powered by the [Mihomo](https://github.com/MetaCubeX/mihomo) core. All credit for the underlying work goes to the upstream projects; see [Acknowledgments](#acknowledgments).

<p><strong>Another Better Network Toolbox</strong> — лёгкий и высокопроизводительный кроссплатформенный инструмент маршрутизации и отладки DNS на базе Mihomo</p>

<p>
  <a href="https://github.com/ZaneZhanghz/Zaneon/releases/latest"><img src="https://img.shields.io/github/v/release/ZaneZhanghz/Zaneon?style=flat-square&label=Release&labelColor=1f2328&color=238636" alt="Latest Release" /></a>
  <a href="https://github.com/MetaCubeX/mihomo/releases/latest"><img src="https://img.shields.io/github/v/release/MetaCubeX/mihomo?style=flat-square&label=Mihomo&labelColor=1f2328&color=6e40c9" alt="Mihomo Core" /></a>
</p>

<p>
  <a href="#features">Возможности</a> &nbsp;·&nbsp;
  <a href="#download">Скачать</a> &nbsp;·&nbsp;
  <a href="#faq">FAQ</a> &nbsp;·&nbsp;
  <a href="#developer-guide">Для разработчиков</a> &nbsp;·&nbsp;
  <a href="#support-and-recommendations">Поддержка</a> &nbsp;·&nbsp;
  <a href="#acknowledgments">Благодарности</a>
</p>

<p>
  <sub>
    <a href="../README.md">简体中文</a> &nbsp;/&nbsp;
    <a href="README_en.md">English</a> &nbsp;/&nbsp;
    <strong>Русский</strong> &nbsp;/&nbsp;
    <a href="README_fa.md">فارسی</a> &nbsp;/&nbsp;
    <a href="README_ja.md">日本語</a> &nbsp;/&nbsp;
    <a href="README_ko.md">한국어</a>
  </sub>
</p>

<br />

<img src="../snapshots/home.jpg" alt="Интерфейс Zaneon на ПК и мобильных устройствах" width="100%" />

</div>

<br />

<a id="features"></a>
## Основные возможности

<table>
  <tr>
    <td width="50%" valign="top">
      <p><strong>Стабильная производительность и готовность из коробки</strong></p>
      <ul>
        <li>Продуманная предустановленная обработка разрешений, режим TUN и управляемая маршрутизация — готово к работе сразу после установки</li>
        <li>Глубокая оптимизация памяти и энергопотребления: нативный холодный запуск, Doze и умный автозапуск/остановка на мобильных; низкое потребление ресурсов в фоне на ПК</li>
        <li>Парсинг и проверка конфигураций на стороне ядра не блокируют интерфейс; устойчивость к сложным сетевым условиям и двойная проверка для длительной стабильной работы</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>Синхронизация и гибкая настройка</strong></p>
      <ul>
        <li>Зашифрованное резервное копирование и синхронизация через WebDAV, объединение профилей и визуальное редактирование параметров, узлов и правил с мгновенным применением</li>
        <li>Динамически компонуемые модульные виджеты главной страницы, управление группами прокси из системного трея на всех платформах и глобальные горячие клавиши</li>
        <li>Динамические цвета Material 3, чисто-чёрная тема, пользовательские обои, иконки и заголовки, а также множество анимаций теста скорости</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p><strong>Универсальные инструменты и скрипты</strong></p>
      <ul>
        <li>Впервые встроенный эксклюзивный поиск правил, а также проверка разблокировки стримингов, спидтест, трассировка DNS, диагностика маршрутов, проверка STUN/NAT, iPerf3 и другое</li>
        <li>Высокопроизводительный редактор <code>Code_forge</code> и высокопроизводительный движок скриптов на Rust для комфортной работы с крупными конфигурациями</li>
        <li>Внешние JavaScript-скрипты переопределения могут автоматически <a href="#script-ui">привязываться к графическим переключателям</a> — гибкая настройка без потери удобства</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <p><strong>Экосистема платформ и проверяемая безопасность</strong></p>
      <ul>
        <li>Нативная поддержка ARM64 на ПК, сборки <code>Compatible</code> для старых процессоров, полная адаптация под Android TV с импортом по QR-коду</li>
        <li>Актуальная ветка ядра Mihomo, поддержка Age-шифрования конфигураций; минимальные разрешения на всех платформах, без рекламы и без фонового сбора данных</li>
      </ul>
    </td>
  </tr>
</table>

<br />

<a id="download"></a>
## Установка и загрузка

Скачайте актуальный установочный пакет для вашей платформы на странице **[GitHub Releases](https://github.com/ZaneZhanghz/Zaneon/releases/latest)**:

| Платформа | Минимальные требования | Архитектуры / Версии | Примечание |
| :--- | :--- | :--- | :--- |
| **Windows** | Windows 8.1+ | `x64` / `arm64` | встроенная настройка прав |
| **macOS** | macOS 12.0+ | `Apple Silicon` / `Intel` | Установочный образ `.dmg` |
| **Linux** | Kernel 5.4+ | `x64` / `arm64` | Стандартная сборка и `Compatible` для старых CPU |
| **Android** | Android 7.0+ | `ARMv8` / `ARMv7` / `x86_64` / `Universal` | Для современных устройств рекомендуется `ARMv8` |
| **Android TV** | Android 7.0+ | `ARMv8` / `ARMv7` (32-bit) | Полная адаптация под пульт и большой экран |
| **HarmonyOS NEXT** | — | Android APK | Стабильно работает через [Droiton](https://harmonyos.cool/android-app) |


<br />

<a id="faq"></a>
## Часто задаваемые вопросы

<details>
<summary><strong>Сборки для старого оборудования и требования Android</strong></summary>
<br />

- **Android**: требуется Android 7.0+ — убедитесь, что приложению выданы необходимые права на работу в фоне
- **Старые ПК**: если процессор не поддерживает современные наборы инструкций, выберите соответствующую сборку `Compatible`
- **Безопасность и приватность**: исходный код полностью открыт, сборки выполняются автоматически в CI/CD, телеметрия отсутствует

</details>

<details>
<summary><strong>Права на ПК и виртуальный интерфейс TUN</strong></summary>
<br />

- **Windows**: установщик автоматически настраивает права администратора — повторная авторизация при обычной работе не требуется
- **macOS / Linux**: при включении режима TUN введите системный пароль в диалоговом окне для выдачи прав
- **Диагностика**: при ошибках убедитесь, что другие прокси-клиенты не занимают те же порты, и приложите Debug-логи при создании Issue

</details>

<details>
<summary><strong>Предупреждение безопасности при первом запуске на macOS</strong></summary>
<br />

Скачайте `.dmg` для вашей архитектуры (Intel / Apple Silicon) и перетащите Zaneon в папку `Программы (Applications)`

Поскольку [коммерческий сертификат Apple Developer пока не приобретён](https://support.apple.com/en-us/102445), для первого запуска используйте один из способов:

1. **Рекомендуется**: откройте `Finder → Программы`, нажмите **правой кнопкой мыши по Zaneon → Открыть** и подтвердите запуск в окне
2. **Альтернатива**: при блокировке перейдите в `Системные настройки → Конфиденциальность и безопасность`, найдите Zaneon и нажмите **Открыть всё равно**

При первом включении TUN введите пароль системы для создания виртуального сетевого интерфейса

</details>

<details>
<summary><strong>Ошибки импорта подписки и диагностика узлов</strong></summary>
<br />

- При сбое импорта сначала попробуйте сбросить ссылку подписки в личном кабинете провайдера
- Если проблема сохраняется, проверьте формат конфигурации у провайдера; если это ошибка клиента — смело открывайте Issue

</details>

<br />

<a id="developer-guide"></a>
## Для разработчиков

<details>
<summary><strong>Сборка из исходного кода (на примере Windows)</strong></summary>
<br />

- **ОС**: Windows 10 и выше
- **Зависимости**: `Git`, `Visual Studio`, `Flutter 3.47.x`, `Golang`, `Inno Setup`, `Rust`

```bash
# Установка зависимостей
flutter pub get

# Сборка только ядра Core
dart .\setup.dart windows --arch amd64 --out core

# Полная сборка приложения (--compatible для старых CPU)
dart .\setup.dart windows --arch amd64 --out app --compatible
```

Готовые артефакты сборки сохраняются в каталоге `dist/`

</details>

<a id="script-ui"></a>
<details>
<summary><strong>Интеграция пользовательских скриптов переопределения с UI</strong></summary>
<br />

Zaneon позволяет автоматически связывать внешние JavaScript-скрипты с графическими переключателями. На примере [MyClash](https://github.com/AIsouler/MyClash) от AIsouler добавьте в первую строку скрипта:

```js
const Compatible_With_Bettbox = { ruleOptionsEnable: true }; // legacy marker name, kept for script compatibility
```

Если скрипт содержит переключатели как для политик/групп, так и для прочих опций, укажите имена групп в `policyGroupOptions`; остальные переключатели будут автоматически вынесены в подменю «Другие настройки» (если поле не задано или имена не совпадают, все переключатели отображаются общим списком):

```js
const Compatible_With_Bettbox = {
  ruleOptionsEnable: true,
  // Имена должны точно совпадать с ключами в ruleOptionsEnable
  policyGroupOptions: ['🚀 节点选择', '🛑 广告拦截'],
};
```

</details>

<br />

<a id="support-and-recommendations"></a>
## Поддержка и рекомендации

Zaneon is developed in the open at [github.com/ZaneZhanghz/Zaneon](https://github.com/ZaneZhanghz/Zaneon). Bug reports and feature requests are welcome in [Issues](https://github.com/ZaneZhanghz/Zaneon/issues). Zaneon carries no affiliate/referral links and no donation addresses; any such links in older copies belong to upstream Bettbox.

<br />

<a id="acknowledgments"></a>
## Благодарности


- **[Bettbox](https://github.com/appshubcc/Bettbox)**: Zaneon is a fork of Bettbox, licensed under GPL-3.0 — sincere thanks to the Bettbox authors and contributors
- **[FlClash](https://github.com/chen08209/FlClash)**: проект вырос из замечательного FlClash — искренняя благодарность автору за новаторскую работу
- **[Mihomo](https://github.com/MetaCubeX/mihomo)**: мощное и гибкое ядро
- **[Contributors](https://github.com/ZaneZhanghz/Zaneon/graphs/contributors)**: спасибо всем, кто вносит вклад в код, сообщает об ошибках и развивает сообщество

Также благодарим за вдохновение следующие проекты с открытым исходным кодом: [Zashboard](https://github.com/Zephyruso/zashboard), [CMFA](https://github.com/MetaCubeX/ClashMetaForAndroid), [Sparkle](https://github.com/xishang0128/sparkle), [SFA](https://github.com/SagerNet/sing-box-for-android), [HUSI](https://github.com/xchacha20-poly1305/husi), [V2rayN](https://github.com/2dust/v2rayN), [Bett-rules](https://github.com/appshubcc/bett-rules)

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

## Лицензия

Проект распространяется под лицензией [GPL-3.0 License](../LICENSE)
