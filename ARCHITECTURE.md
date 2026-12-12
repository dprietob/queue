# ARCHITECTURE.md

> Documento de referencia arquitectónica del proyecto. Todo el código generado, refactorizado o revisado debe respetar las decisiones aquí descritas. No inferir ni proponer alternativas salvo que se indique explícitamente.

---

## 1. Visión general

**queue** es una aplicación de escritorio para Linux que funciona como **gestor de tareas**. Está escrita como un **monolito modular** en Vala 0.56 + GTK4 + libadwaita 1.9, con persistencia local en SQLite.

La aplicación es **dirigida por eventos**: la interacción del usuario llega a través de la UI (señales de GTK y `Gio.SimpleAction`), nunca mediante un ciclo petición/respuesta de servidor. La arquitectura por capas que se describe a continuación organiza la lógica de negocio detrás de esa UI.

---

## 2. Estructura del proyecto

```
/
├── src/
│   ├── modules/
│   │   └── module-name/            # Módulo de la aplicación (p. ej. Tasks)
│   │       ├── models/             # Acceso a datos: única capa que habla con SQLite
│   │       ├── validators/         # Única capa de validación de datos
│   │       ├── actions/            # Casos de uso atómicos
│   │       ├── controllers/        # Controladores de UI (presenters delgados)
│   │       ├── services/           # Lógica reutilizable entre actions
│   │       └── ui/                 # Widgets GTK4/libadwaita y plantillas .ui
│   ├── database/
│   │   ├── migrations/             # Migraciones de esquema SQLite
│   └── Main.vala                   # Punto de entrada (Adw.Application)
├── data/                           # .desktop, AppStream, iconos, GResource, GSettings schema
├── po/                             # Internacionalización (gettext)
└── README.md
```

> El punto de entrada compilado es `src/Main.vala` (ver `src/meson.build`). Este nombre debe mantenerse consistente entre `meson.build`, `POTFILES` y la documentación.

---

## 3. Tecnologías

| Capa            | Tecnología                                  |
| --------------- | ------------------------------------------- |
| Lenguaje        | Vala 0.56                                   |
| Toolkit de UI   | GTK4 (>= 4.21.1)                            |
| Componentes UI  | libadwaita 1.9 (`libadwaita-1`)             |
| Persistencia    | SQLite (datos) + GSettings (preferencias)   |
| Build           | Meson + Ninja                               |
| i18n            | gettext                                     |
| Formato         | Uncrustify                                  |

---

## 4. Principios generales

- **Solo los modelos acceden a la base de datos.** Queda prohibido el uso de SQL en cualquier otra parte del código.
- **Arquitectura por módulos.** Toda la lógica de negocio vive en `src/modules/`.
- **La UI no contiene lógica de negocio** ni accede a datos: solo presenta y emite intenciones del usuario.
- **Vala 0.56.** Todo el código debe ser compatible con Vala 0.56 y aprovechar sus características cuando mejoren la legibilidad o la seguridad.
- **GObject como base.** Las entidades y los componentes de UI son clases GObject; la comunicación entre capas se apoya en propiedades, señales y `Gio.SimpleAction`.

---

## 5. Estructura de un módulo

Cada módulo sigue esta estructura fija (ejemplo del módulo `Tasks`):

```
src/modules/Tasks/
├── actions/
│   └── CreateTaskAction.vala
├── validators/
│   └── TaskStoreValidator.vala
├── factories/
│   └── TaskFactory.vala
├── models/
│   └── Task.vala
├── controllers/
│   └── TaskListController.vala
├── services/
│   └── TaskService.vala
└── ui/
    ├── TaskRow.vala
    └── task-row.ui
```

> Los tests viven fuera del código de producción, en `tests/` en la raíz del proyecto, reflejando la estructura de módulos (ver sección 9).

---

## 6. Flujo de una interacción

```
Interacción del usuario (widget GTK / Gio.SimpleAction)
    └── Controller (presenter delgado)
        └── Validator
            └── Action
                ├── Service   (opcional, lógica reutilizable)
                └── Model     (único acceso a SQLite)
```

**Reglas de flujo:**

- El arranque de la aplicación siempre es `src/Main.vala`, que crea la `Adw.Application`.
- Los **Controllers** son delgados. Traducen eventos de la UI en llamadas a un Validator y a una Action, y reflejan el resultado en la UI (actualizar un `GListModel`, mostrar un `Adw.Toast`, etc.). No contienen lógica de negocio ni validación propia.
- Los **Validators** son la **única** capa de validación. Definen `rules()` y `messages()` (mensajes traducidos, uno por regla). Se invocan antes de ejecutar la Action.
- Las **Actions** contienen la orquestación de **un único** caso de uso (`CreateTaskAction`, `CompleteTaskAction`, `DeleteTaskAction`). Una Action hace una sola cosa.
- Los **Services** encapsulan lógica reutilizable entre Actions (cálculos de fechas, ordenación, recurrencia de tareas…). Una Action puede usar uno o varios Services.
- Los **Models** abstraen la lectura y escritura en SQLite y modelan los atributos y tipos de cada entidad.

---

## 7. Base de datos

- Motor: **SQLite**, exclusivamente para datos de la aplicación (tareas, listas, etiquetas…).
- El fichero de base de datos reside en el directorio de datos del usuario según XDG: `GLib.Environment.get_user_data_dir()` (p. ej. `~/.local/share/queue/queue.db`). Nunca en el directorio de instalación.
- Las **consultas siempre usan sentencias preparadas con parámetros vinculados.** Nunca se interpolan variables en el SQL.
- Las **migraciones** viven en `src/database/migrations/` con prefijo de orden y módulo: `001_tasks_create_tasks_table.vala`. Se aplican automáticamente al arrancar, controlando la versión aplicada con `PRAGMA user_version`.
- **Durante el desarrollo previo a la publicación**, todos los cambios sobre una misma tabla se consolidan en su migración de creación (p. ej. un campo nuevo en `groups` se añade directamente al `CREATE TABLE` de `001_create_groups_table.vala`), en lugar de crear migraciones incrementales. Una vez publicada la aplicación, cada cambio de esquema pasará a ser una migración independiente.
- Los **seeders** (`src/database/seeders/`) cargan datos iniciales en el primer arranque (p. ej. listas por defecto). `DatabaseSeeder.vala` orquesta los seeders de cada módulo.
- Las **factories** viven dentro del módulo (`factories/`) y se usan sobre todo para generar datos en los tests.
- Las **preferencias de la aplicación** (tema, estado de ventana, opciones de usuario) se guardan con **GSettings**, no en SQLite.
- Ningún cambio de datos se hace con scripts sueltos: todo pasa por una migración o un seeder.

---

## 8. UI — GTK4 + libadwaita

- La UI **no accede a la base de datos** y **no contiene lógica de negocio**. Toda interacción con los módulos pasa por los Controllers de `src/modules/{módulo}/controllers/`.
- La interfaz se construye con **plantillas composite** (`Gtk.Template` + ficheros `.ui`), declarando widgets con `[GtkChild]` y callbacks con `[GtkCallback]`. Se evita construir jerarquías de widgets a mano cuando una plantilla `.ui` es más clara.
- Los comandos del usuario (menús, atajos de teclado, botones de barra) se exponen mediante `Gio.SimpleAction` y `GActionMap`, no conectando lógica directamente a señales de bajo nivel.
- Se usan componentes de libadwaita siempre que existan: `Adw.ApplicationWindow`, `Adw.HeaderBar`, `Adw.NavigationSplitView`, `Adw.PreferencesDialog`, `Adw.ToastOverlay`, `Adw.StatusPage`, `Adw.AboutDialog`, etc.
- Las listas de tareas se modelan con `GListModel` (p. ej. `GLib.ListStore`) renderizadas con `Gtk.ListView`/`Gtk.ColumnView` y factories de fila, no construyendo filas manualmente.
- El binding de datos entre modelos y widgets se hace con propiedades GObject y `bind_property` / `Gtk.Expression`.
- La UI **respeta el esquema de color y los estilos del sistema** a través de `Adw.StyleManager`. Se usan los estilos CSS y la iconografía por defecto del sistema; no se incrustan temas propios.
- Todas las cadenas visibles se marcan como traducibles con `_()`.
- La UI se compone de componentes atómicos que solo se ocupan de presentación.

---

## 9. Testing

- Los tests viven en `tests/` en la raíz, reflejando la estructura de módulos, con subdirectorios `feature/` y `unit/`.
- **Tests de feature:** prueban un caso de uso completo (intención de UI → resultado), usando una base de datos SQLite en memoria.
- **Tests unitarios:** prueban Actions y Services de forma aislada, con dobles de prueba cuando corresponda.
- Los tests se ejecutan con `meson test` (registrados con `test()` en Meson y apoyados en GLib `Test`).
- Ningún test escribe en la base de datos de desarrollo del usuario.

---

## 10. Convenciones de nombrado

| Elemento    | Convención                      | Ejemplo                                       |
| ----------- | ------------------------------- | --------------------------------------------- |
| Módulos     | PascalCase singular             | `Tasks`, `Lists`, `Tags`                      |
| Actions     | verbo + sustantivo + sufijo     | `CreateTaskAction`, `CompleteTaskAction`      |
| Services    | PascalCase + sufijo             | `TaskService`, `RecurrenceService`            |
| Models      | PascalCase singular             | `Task`, `TaskList`, `Tag`                     |
| Validators  | PascalCase descriptivo + sufijo | `TaskStoreValidator`, `TaskUpdateValidator`   |
| Controllers | PascalCase descriptivo + sufijo | `TaskListController`, `TaskFormController`    |
| Widgets UI  | PascalCase + plantilla `.ui`    | `TaskRow` + `task-row.ui`                     |
| Factories   | PascalCase + sufijo             | `TaskFactory`                                 |

> Los ficheros Vala usan PascalCase (`CreateTaskAction.vala`); las plantillas `.ui` usan kebab-case (`task-row.ui`), según la convención habitual de GTK.

---

## 11. Lo que está explícitamente prohibido

- Lógica de negocio en Controllers, Models, Validators o en la UI.
- Validación fuera de Validators.
- Código de negocio fuera de `src/modules/`.
- Múltiples responsabilidades en una sola Action.
- Acceso directo a la base de datos desde la UI o desde los Controllers.
- Interpolar variables en consultas SQL (siempre sentencias preparadas).
- Incrustar temas o estilos propios que rompan la apariencia del sistema.

---

_Este documento debe mantenerse actualizado cuando se tomen nuevas decisiones arquitectónicas relevantes._
