# Samsung Health Data SDK

`samsung-health-data-api-1.1.0.aar` é o Samsung Health Data SDK (lê o que
está guardado no app Samsung Health do celular). Baixado de
[Samsung Developer — Health Data SDK](https://developer.samsung.com/health/data/overview.html).
O arquivo não vai para o git (repositório público, SDK proprietário): baixe
com a conta de desenvolvedor Samsung e coloque nesta pasta antes do build
Android.
Não confundir com o Sensor SDK (`samsung-health-sensor-api-*.aar`), que é para
app de Galaxy Watch.

O `build.gradle.kts` do app já inclui o AAR, `gson`, `kotlinx-coroutines-android`
e o plugin `kotlin-parcelize`. O SDK pede API 29; o manifest usa
`tools:overrideLibrary` para manter o minSdk 26 e a ponte só chama o SDK no
Android 10+.

Sem parceria aprovada pela Samsung, a leitura só funciona com o developer mode
do Samsung Health ligado (Configurações › Sobre o Samsung Health, tocar 10x na
versão). Para publicar, a parceria registra `dev.prism.lumen` e o SHA-256 do
certificado de assinatura do Play (não o de upload).
