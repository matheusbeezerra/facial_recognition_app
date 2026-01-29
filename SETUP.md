# Face Auth - Setup

## Modelo de Reconhecimento Facial

Para que o reconhecimento facial funcione, você precisa adicionar o modelo MobileFaceNet:

### Download do Modelo

1. Baixe o modelo MobileFaceNet (.tflite):
   - [InsightFace MobileFaceNet](https://github.com/sirius-ai/MobileFaceNet_TF)
   - Ou procure por "mobilefacenet.tflite" em repositórios públicos

2. Coloque o arquivo `mobilefacenet.tflite` em:
   ```
   assets/models/mobilefacenet.tflite
   ```

### Especificações do Modelo

O app espera um modelo com as seguintes especificações:
- **Input**: `[1, 112, 112, 3]` - Imagem RGB 112x112
- **Output**: `[1, 192]` - Vetor de embedding de 192 dimensões

### Configuração do TFLite Flutter

Para Android, adicione no `android/app/build.gradle.kts`:

```kotlin
android {
    // ...
    aaptOptions {
        noCompress += "tflite"
    }
}
```

### Executando o App

```bash
# Instalar dependências
flutter pub get

# Executar no dispositivo
flutter run
```

## Funcionalidades

- **Registro Facial**: Cadastra o rosto do usuário com um nome
- **Login Facial**: Autentica usando reconhecimento facial
- **Detecção de Liveness**: Verifica se é uma pessoa real através de:
  - Piscar os olhos
  - Virar a cabeça para o lado

## Requisitos

- Flutter 3.10+
- Dispositivo físico (emulador não possui câmera real)
- Android SDK 21+ / iOS 12+

## Arquitetura

```
lib/
├── main.dart                 # Entry point
├── services/
│   ├── database_service.dart      # Hive storage
│   ├── face_detector_service.dart # ML Kit face detection
│   ├── face_recognition_service.dart # TFLite embeddings
│   └── liveness_service.dart      # Liveness detection
├── screens/
│   ├── login_screen.dart     # Login with liveness
│   ├── register_screen.dart  # Face registration
│   └── home_screen.dart      # Post-auth home
└── widgets/
    ├── camera_view.dart      # Camera preview
    └── face_painter.dart     # Face overlay
```

## Tecnologias

- **Flutter**: Framework UI
- **Google ML Kit**: Detecção facial e landmarks
- **TensorFlow Lite**: Reconhecimento facial (embeddings)
- **Hive**: Banco de dados local para embeddings
