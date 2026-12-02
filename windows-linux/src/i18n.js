// Portuguese or English: L("Pronto", "Ready"). The language comes from the core
// (`get_settings` → `lang`, with "auto" already resolved) and is set with setLang().
let lang = "pt";

export const L = (pt, en) => (lang === "en" ? en : pt);
export const getLang = () => lang;
/** Locale for Intl (numbers and dates). */
export const locale = () => (lang === "en" ? "en-US" : "pt-BR");

/** Returns true if the language changed. */
export function setLang(l) {
  const next = l === "en" ? "en" : "pt";
  const changed = next !== lang;
  lang = next;
  document.documentElement.lang = locale() === "en-US" ? "en" : "pt-BR";
  return changed;
}
