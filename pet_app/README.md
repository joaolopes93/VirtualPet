# DigiPet (Flutter)

App de animal virtual com base de dados SQLite no próprio telemóvel.

## Pôr no telemóvel (sem instalar nada no computador)

1. Cria uma conta no GitHub e um repositório **público** (necessário para o GitHub Pages gratuito).
2. No repositório: **Settings > Pages > Source: GitHub Actions**.
3. Envia o conteúdo desta pasta para o ramo `main` (GitHub Desktop é o mais simples).
   Confirma que a pasta escondida `.github` também foi. Se não, cria o ficheiro
   `.github/workflows/build.yml` com **Add file > Create new file**.
4. Abre o separador **Actions** e espera que o "Build" fique verde.

**Android:** na execução, descarrega `pet-android`, extrai o `app-release.apk`,
abre-o no telemóvel e autoriza a instalação.

**iPhone:** abre no Safari `https://O-TEU-UTILIZADOR.github.io/NOME-DO-REPOSITORIO/`,
carrega em **Partilhar > Adicionar ao ecrã principal**.

Atenção: cada APK novo é assinado com uma chave diferente. Para atualizar no Android
é preciso desinstalar o anterior, o que apaga o progresso.

## Com Flutter instalado no computador

    flutter create --platforms=android,ios,web --project-name pet_app .
    flutter pub get
    flutter run

Para web, antes: `dart run sqflite_common_ffi_web:setup`.
Uma app iOS nativa só se compila num Mac com Xcode.

## Base de dados
Tabelas: `pet`, `activities` (histórico), `challenges`, `items`, `badges`,
`messages`, `friends`. Fica só no telemóvel.

## Movimento e exercício
- **GPS:** só com a app aberta e o ecrã ligado.
- **Flexões e agachamentos:** câmara com MediaPipe Pose, só na versão web. O vídeo não sai do telemóvel.
  Na primeira utilização precisa de internet para descarregar o modelo.

## Ainda simulado
Participantes fictícios e dias avançados com um botão. O registo manual serve para demonstrações.
