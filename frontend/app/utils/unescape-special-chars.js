export default function unEscapeSpecialChars(string) {
  if(!string) return string;
  return string.replace(/&amp;/g,'&')
  .replace(/&lt;/g,'<')
  .replace(/&gt;/g,'>')
  .replace(/&quot;/g,'"')
  .replace(/&apos;/g,"'")
  .replace(/&#39;/g, "'");
}
