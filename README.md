# 🐾 PetLife

**PetLife** es una aplicación móvil desarrollada en **Swift (iOS)** que tiene como objetivo facilitar la gestión y el cuidado de mascotas.  
Con esta app puedes registrar tus mascotas, llevar control de información importante y gestionar datos de manera local y en la nube.

---

## 📱 Características principales

- 📋 **Registro de mascotas** con datos básicos (nombre, edad, raza, etc.).  
- 💾 **Persistencia local** utilizando **Core Data**.  
- ☁️ **Integración con Firebase** para autenticación y almacenamiento remoto.  
- 🎨 **Interfaz 100% programática** (sin Storyboards), optimizada para iOS.  
- 🔐 **Sistema de login/registro** con validación de correo y contraseña.  
- 🗂️ **Diseño modular** con separación de vistas y controladores.

---

## 🛠️ Tecnologías utilizadas

- **Swift 5**
- **Xcode 15.4**
- **Core Data**
- **Firebase Authentication**
- **Firebase Firestore**
- **UIKit (interfaz programática)**
- **MVC / MVVM (según vistas)**

---

## 📂 Estructura del proyecto

PetLife
│── PetLife.xcodeproj # Proyecto de Xcode
│── PetLife/ # Código fuente principal
│ ├── Models/ # Modelos de datos (Core Data, entidades)
│ ├── Views/ # Interfaces programáticas
│ ├── ViewModels/ # Lógica de presentación
│ └── Controllers/ # Controladores de vistas
│── PetLifeTests/ # Pruebas unitarias
│── PetLifeUITests/ # Pruebas de interfaz

---

## 🚀 Instalación y ejecución

1. Clonar el repositorio:
   ```bash
   git clone https://github.com/291efx/PetLife.git
   
2. Abrir el proyecto en Xcode 15.4 o superior:
   open PetLife.xcodeproj

3. Instalar dependencias de Firebase (si usas Swift Package Manager o CocoaPods según tu configuración).
4. Configurar el archivo GoogleService-Info.plist con tus credenciales de Firebase.
5. Ejecutar en un simulador o dispositivo real con iOS 17 o superior.

📌 Futuras mejoras

📲 Recordatorios para vacunas y citas veterinarias.

📍 Integración con mapas para ubicar veterinarias cercanas.

🖼️ Subida de fotos de las mascotas a Firebase Storage.

📊 Dashboard con estadísticas de salud.

👨‍💻 Autor

Desarrollado por Erick Fiestas Plaza
📧 erick.fiestas.plaza.20@gmail.com

🌐 Portafolio

📝 Licencia

Este proyecto es de uso académico y personal.
Si deseas utilizarlo con fines comerciales, por favor contacta al autor.
