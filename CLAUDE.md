# CLAUDE.md

> Antes de generar, modificar o revisar cualquier código, lee y respeta el fichero `ARCHITECTURE.md` ubicado en la raíz del proyecto.

**Queue** es una aplicación de escritorio para Linux: un **gestor de tareas** escrito en Vala 0.56 + GTK4 + libadwaita 1.9, con persistencia local en SQLite.

---

## Objetivo

Este proyecto debe mantenerse con un enfoque profesional, priorizando:

- legibilidad,
- mantenibilidad,
- simplicidad,
- desacoplamiento,
- y facilidad de evolución.

---

## Arquitectura y diseño

- Seguir siempre los principios SOLID.
- Aplicar Clean Code en cada nueva implementación.
- Priorizar soluciones simples siguiendo el principio KISS.
- Evitar complejidad accidental y abstracciones innecesarias.
- Favorecer la composición sobre la herencia siempre que sea posible.
- Mantener las responsabilidades claramente separadas y bien definidas.

### Estructura de módulos

El proyecto usa una arquitectura **monolito modular**. Todo el código de negocio vive en `src/modules/{nombre-modulo}/`. La estructura de cada módulo es fija — no añadir carpetas fuera de las definidas en `ARCHITECTURE.md`.

### Flujo obligatorio

La aplicación es **dirigida por eventos**: la interacción del usuario llega por la UI (señales GTK y `Gio.SimpleAction`), no por un ciclo petición/respuesta.

```
UI → Controller → Validator → Action → Model
```

- Los **Controllers** son delgados: traducen eventos de la UI en llamadas a un Validator y a una Action, y reflejan el resultado en la UI. No contienen lógica de negocio ni validación.
- Las **Actions** contienen la lógica de un único caso de uso.
- Los **Services** encapsulan lógica reutilizable entre Actions.
- Los **Validators** son la única capa de validación. Nunca validar en Controllers ni Actions.
- Todo Validator debe definir el método `messages()` devolviendo los mensajes de error **traducidos**, con un mensaje claro por cada regla declarada en `rules()`.
- Los **Models** definen la capa de datos y son los únicos que pueden acceder a la base de datos.

### Base de datos

- Usar **SQLite** exclusivamente para los datos de la aplicación (tareas, listas, etiquetas…).
- El fichero de base de datos reside en el directorio de datos del usuario según XDG (`GLib.Environment.get_user_data_dir()`), nunca en el directorio de instalación.
- Las **preferencias de la aplicación** (tema, estado de ventana, opciones) se guardan con **GSettings**, no en SQLite.
- Toda migración vive en `src/database/migrations/` con prefijo de orden y módulo.
- Nunca interpolar variables en las consultas: usar siempre **sentencias preparadas con parámetros vinculados**.

### Interfaz de usuario

- La interfaz se desarrolla con **GTK4 y libadwaita 1.9**.
- Construir la UI con **plantillas composite** (`Gtk.Template` + ficheros `.ui`), declarando widgets con `[GtkChild]` y callbacks con `[GtkCallback]`.
- Exponer los comandos del usuario (menús, atajos, botones) mediante `Gio.SimpleAction` y `GActionMap`.
- Usar componentes de libadwaita siempre que existan (`Adw.ApplicationWindow`, `Adw.HeaderBar`, `Adw.NavigationSplitView`, `Adw.PreferencesDialog`, `Adw.ToastOverlay`, `Adw.StatusPage`, `Adw.AboutDialog`…).
- Modelar las listas con `GListModel` + `Gtk.ListView`/`Gtk.ColumnView` y factories de fila; enlazar datos con propiedades GObject y `bind_property`.
- Utilizar **siempre la iconografía por defecto** disponible en los sistemas Linux.
- Respetar **siempre los estilos visuales (CSS) por defecto** del sistema y su esquema de color, gestionado con `Adw.StyleManager`. No incrustar temas propios.
- Marcar todas las cadenas visibles como traducibles con `_()`.

---

## Convenciones de código

### Nombrado

- No abreviar nombres de variables, funciones, clases, constantes ni propiedades.
- Los nombres deben expresar claramente su intención.
- Evitar nombres genéricos: `data`, `value`, `temp`, `manager`, `utils`.

| Correcto               | Incorrecto  |
| ---------------------- | ----------- |
| `offset = 5`           | `cp_ox = 0` |
| `label = "eof"`        | `l = "eof"` |
| `calculate_due_date()` | `calc_dd()` |

### Convenciones específicas por elemento

| Elemento    | Convención                  | Ejemplo              |
| ----------- | --------------------------- | -------------------- |
| Módulos     | PascalCase singular         | `Tasks`, `Lists`     |
| Controllers | PascalCase + sufijo         | `TaskListController` |
| Actions     | verbo + sustantivo + sufijo | `CreateTaskAction`   |
| Services    | PascalCase + sufijo         | `TaskService`        |
| Models      | PascalCase singular         | `Task`, `Tag`        |
| Validators  | descriptivo + sufijo        | `TaskStoreValidator` |

> Ficheros Vala en PascalCase (`CreateTaskAction.vala`); plantillas `.ui` en kebab-case (`task-row.ui`).

---

## Documentación

- Las funciones que no sean auto-explicativas por su nombre deben incluir documentación breve y clara **escrita en inglés**.
- La documentación debe resumir la responsabilidad de la función sin incluir parámetros de entrada ni de salida.
- Evitar comentarios redundantes que repitan literalmente el código.

---

## Calidad del código

- El proyecto usa **Vala 0.56**. Aprovechar sus características cuando mejoren la legibilidad.
- No mezclar distintos lenguajes en el mismo fichero.
- Escribir funciones pequeñas con una única responsabilidad.
- Evitar funciones con múltiples niveles de abstracción.
- Minimizar los efectos secundarios siempre que sea posible.
- Evitar duplicación de lógica.
- Usar comentarios solo cuando aporten contexto que el código no pueda expresar por sí mismo.
- Prevenir siempre la inyección SQL usando sentencias preparadas. Nunca interpolar variables en queries.
- Validar siempre en Validators antes de que los datos lleguen a la Action.
- Acompañar las reglas de `rules()` con el método `messages()`, devolviendo todos los mensajes de error **traducidos**.
- Liberar correctamente los recursos y respetar la propiedad de memoria de GObject (referencias, `owned`/`unowned`).

---

## Prohibiciones explícitas

- No poner lógica de negocio en Controllers, Models, Validators ni en la UI.
- No validar fuera de Validators.
- No crear código de negocio fuera de `src/modules/`.
- No asignar múltiples responsabilidades a una sola Action.
- No acceder a la base de datos desde la UI ni desde los Controllers.
- No introducir dependencias innecesarias.
- No usar hacks temporales.
- No silenciar errores sin justificación explícita.
- No mezclar lógica de presentación con lógica de negocio.
- No incrustar temas o estilos que rompan la apariencia del sistema.

---

## Estilo de código

El formateo del código Vala se gestiona con **Uncrustify**.

Uncrustify es la fuente de verdad para el estilo. No aplicar correcciones de estilo manualmente si Uncrustify las puede resolver.

---

## Compilación

La compilación se realiza usando Meson y Ninja. Para configurar el directorio de compilación, ejecutar:

```shell
meson setup _build
```

Después de cada cambio de código, recompilar con:

```shell
ninja -C _build
```

Una vez compilado, ejecutar la aplicación con:

```shell
./_build/queue
```

Ejecutar los tests con:

```shell
meson test -C _build
```

---

## Añadir un nuevo idioma

1. Añade el código de idioma a `po/LINGUAS` (p. ej. `fr`).
2. Genera el fichero `.po` inicial desde el directorio `_build/`:

```shell
ninja -C _build queue-pot
msginit -l fr -o po/fr.po -i _build/po/queue.pot
```

3. Traduce las cadenas en `po/fr.po`.
4. Recompila con `ninja -C _build`.

### Actualizar las cadenas traducibles

Cuando se añaden o modifican cadenas en el código:

```shell
ninja -C _build queue-update-po
```

Esto actualiza todos los ficheros `.po` existentes con las nuevas cadenas.

---

## Verificación antes de finalizar un cambio

1. Verificar que el proyecto compila y ejecuta correctamente (`ninja -C _build` y `./_build/queue`).
2. Ejecutar Uncrustify y asegurarse de que no hay errores de estilo.
3. Comprobar que no hay warnings de compilación nuevos.
4. Asegurarse de que los cambios no rompen funcionalidad existente.
5. Ejecutar los tests si existen (`meson test -C _build`).

Nunca considerar un cambio completo sin haber realizado estas comprobaciones.
