# Recuperación con código en Café Conecta

La función HTTP `passwordRecovery` envía el código por Resend. El código de seis
dígitos vence a los 90 segundos. Un reenvío reemplaza el reto anterior. La
verificación consume el código en una transacción y devuelve una autorización
de Firebase Authentication para usar con `confirmPasswordReset` en Flutter.

## Activación en cafeconecta-jorlan

1. Habilita el plan Blaze. Cloud Functions v2 y Secret Manager dependen de la
   facturación del proyecto. Verifica el dominio remitente en Resend y crea
   una clave limitada al envío de correos.
2. Comprueba que las reglas desplegadas vedan toda lectura y escritura de
   clientes, autenticados y anónimos, en `/_recuperacionPrivada/{documento}`.
   Las reglas existentes deben conservarse. Una regla de permiso general
   mediante comodín puede dar acceso aunque haya una regla específica de
   denegación. Configura la política TTL de Firestore para el campo
   `eliminarEn` del grupo `_recuperacionPrivada`. La expiración del código se
   valida en el servidor y no depende de cuándo se borre ese documento.
3. En la raíz Flutter, asigna las dos claves en Secret Manager. Usa la clave
   de envío de Resend y un secreto nuevo aleatorio de al menos 32 bytes para
   la clave de recuperación. Introduce ambos valores en el prompt de la CLI.

   ```powershell
   npx -y firebase-tools@latest functions:secrets:set RESEND_API_KEY --project cafeconecta-jorlan
   npx -y firebase-tools@latest functions:secrets:set RECUPERACION_CLAVE --project cafeconecta-jorlan
   ```

4. Durante el despliegue, configura `RECUPERACION_REMITENTE` con una dirección
   del dominio verificado, como `Café Conecta <acceso@tu-dominio.com>`.

   ```powershell
   npx -y firebase-tools@latest deploy --only functions:passwordRecovery --project cafeconecta-jorlan
   ```

5. Con una cuenta de prueba, solicita el código, comprueba su recepción, comprueba
   que el código anterior falle después de un reenvío y termina el cambio
   de contraseña desde la app. El formulario de acceso sigue usando Firebase
   Authentication.

Referencias oficiales de [Cloud Functions](https://firebase.google.com/docs/functions/get-started),
[parámetros y secretos](https://firebase.google.com/docs/functions/config-env),
[reglas de Firestore](https://firebase.google.com/docs/rules/rules-behavior) y
[envío de correo con Resend](https://resend.com/docs/api-reference/emails/send-email).
