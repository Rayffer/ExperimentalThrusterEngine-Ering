# Publicación 1.0.0

Esta preparación parte del ZIP de desarrollo 0.9.11, no de tu commit local. Si has hecho otros cambios, conserva tu copia y aplica únicamente los ficheros de lanzamiento que correspondan; no sobreescribas el repositorio completo sin revisar el diff.

La carpeta `repo-files/` contiene exclusivamente los metadatos y documentos propuestos. Compáralos con tus versiones locales antes de copiarlos. Si ya tienes el script PowerShell validado y has eliminado el sprite fantasma, no necesitas repetir esos cambios. Las descripciones y la validación pueden guardarse en `docs/release/`.

## Portal

1. Assets: título `Experimental Thruster Engine-ering - Assets`, ID `experimental-thruster-engine-ering-assets`, categoría Internal, versión 1.0.0. Resumen: Shared graphics for Experimental Thruster Engine-ering. Install the main mod to play. Descripción: portal-assets-en.md.
2. Principal: título `Experimental Thruster Engine-ering`, ID `experimental-thruster-engine-ering`, categoría Content, versión 1.0.0, etiquetas Transportation y Space si están disponibles. Resumen: Engineer space thrusters with four planetary subsystems and Promethean resonance. Experiment, discover 21 configurations and tailor your fleet to its mission. Descripción: portal-main-en.md (traducción española opcional).
3. En ambos: autor Rayffer, homepage https://github.com/Rayffer/Experimental-Thruster-Engine-Ering. Licencia: MIT solo para código/documentación original; conservar exclusiones de recursos de terceros. Si el portal requiere una licencia única que cubra todo el paquete, utilizar una licencia personalizada con ese alcance, especialmente en Assets.
4. Publicar Assets primero; después el principal. Descargar desde el gestor de mods y probar en una partida de copia. Mantener el aviso de multijugador no probado.
5. Crear el tag v1.0.0 y el release de GitHub con release-notes.md. Antes de redistribuir recursos fuera del portal, revisar los términos de Wube y la procedencia de los gráficos. https://www.factorio.com/terms-of-service

## Comprobaciones antes de subir

- [ ] Revisar diff con el repositorio local y preservar cambios propios.
- [ ] Ejecutar tests/run.py y el script build_factorio.ps1 en Windows.
- [ ] Arrancar Factorio con ambos paquetes 1.0.0, comprobar log y cargar una copia de partida anterior.
- [ ] Revisar derechos de redistribución, dependencias y avisos legales.
- [ ] Añadir capturas finales del banco, motores y biblioteca con descubrimientos ocultos; evitar spoilers de combinaciones y recetas.
- [ ] Publicar Assets y después el mod principal.
- [ ] Instalar desde el portal y repetir una prueba de ingeniería.
- [ ] Crear etiqueta y release en GitHub.

No se ha publicado ni verificado multijugador. Las capturas promocionales finales quedan a elección del autor.
