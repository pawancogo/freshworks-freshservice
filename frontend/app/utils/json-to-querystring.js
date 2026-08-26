export default function jsonToQuerystring(givenObj) {
  const reducer = (obj, parentPrefix = null) => (prev, key) => {
    const val = obj[key];
    const prefix = parentPrefix ? `${parentPrefix}[${key}]` : key;

    if (val == null || typeof val === 'function') {
      return prev;
    }

    if (['number', 'boolean', 'string'].includes(typeof val)) {
      prev.push(`${prefix}=${val}`);
      return prev;
    }

    prev.push(Object.keys(val).reduce(reducer(val, prefix), []).join('&'));
    return prev;
  };

  return Object.keys(givenObj).reduce(reducer(givenObj), []).join('&');
}
