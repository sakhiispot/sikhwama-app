/// Address of the Sikhwama JavaScript backend (the Vercel project).
///
/// After you deploy the backend on Vercel, paste its address here,
/// e.g. 'https://sikhwama-api.vercel.app'  (no slash at the end).
const String backendUrl = String.fromEnvironment(
  'BACKEND_URL',
  defaultValue: 'https://sikhwama-api.vercel.app',
);
