# Círculo Azul · Protocolo Azul

App web instalable para que la búsqueda de una persona con autismo que se pierde empiece en los primeros minutos. Nació en Bolivia, por iniciativa de familias.

> **Es una demo en revisión.** No está operativa ni aprobada por ninguna autoridad. No reemplaza a la Policía. Ante una desaparición real en Bolivia, llama al **110** de inmediato; no hay que esperar 24 horas.

## Qué hace

- Ficha de la persona: cómo se comunica, qué la calma y cómo acercarse.
- Zonas seguras: si sale sin aviso, la familia tiene 3 minutos para confirmar antes de activar la alerta.
- Protocolo Azul: ocho pasos guiados, desde llamar al 110 hasta ampliar la zona. Cada paso se confirma y habilita el siguiente.
- Mensajes listos para familia, vecinos, cámaras y red de búsqueda. **La app no los envía sola:** la familia elige a quién y los manda.
- Espera de respuestas: si nadie contesta, recuerda insistir.
- Apoyo para decidir en los momentos difíciles.
- Rastreo del celular o enlace al mapa de la pulsera, visible solo para la familia.
- Guardianes solidarios, con solicitud y verificación.
- Puesto de mando para la coordinación.
- Funciona sin conexión y guarda los datos en el celular.

La tienda, los precios y las campañas incluidas son **datos de ejemplo**.

## Probarla

Necesitas Node.js 20 o superior.

```
npm start
```

Abre la dirección que aparece. Sin configurar nada, funciona solo en ese navegador.

## Conectar un servidor

1. Crea un proyecto nuevo en [Supabase](https://supabase.com) y ejecuta `supabase/esquema.sql` en el SQL Editor.
2. En Authentication, **desactiva el registro público** de usuarios.
3. Crea el usuario de coordinación y agrégalo a la tabla `coordinadores`.
4. Completa `config.js` con la URL y la clave **publicable**.
5. Sube los archivos a un hosting con HTTPS. La ubicación no funciona sin HTTPS.

## Seguridad

El público no puede leer nombres, fichas ni teléfonos. Ve las alertas a menos de 5 km sin nombre y con posición aproximada. La ficha completa la ven guardianes aprobados y coordinación. Solo la familia que activó una alerta, o la coordinación, puede cerrarla.

```
npm install
npm test
```

La prueba revisa esas reglas en una base de datos local. Para reportar un fallo, lee [SECURITY.md](SECURITY.md).

**Límites conocidos:** no hay freno contra alertas falsas masivas, notificaciones push ni conexión directa con rastreadores GPS: solo se puede guardar el enlace a su mapa. El rastreo del celular funciona con la página abierta y la pantalla encendida, y borra cada señal a los 7 días. Resuélvelos antes de usarla con personas reales.

## Agradecimiento

Las pautas de búsqueda y de acercamiento toman como referencia el protocolo que propone y comparte José Cirelli, en Instagram [@jose_autismoytea](https://www.instagram.com/jose_autismoytea/). No es un protocolo oficial. Si reutilizas esas pautas, menciónalo también.

## Licencia

Código bajo [AGPL-3.0](LICENSE): puedes usarlo, cambiarlo y compartirlo; si ofreces una versión modificada, incluso como servicio en internet, debes publicar tus cambios. El nombre y el logotipo de Círculo Azul no están incluidos en la licencia.
