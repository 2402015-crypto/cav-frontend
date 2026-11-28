export function capitalizeFirstLetter(value) {
  return String(value ?? '').replace(/^(\s*\p{L})/u, (firstLetter) => firstLetter.toLocaleUpperCase('es-MX'))
}
