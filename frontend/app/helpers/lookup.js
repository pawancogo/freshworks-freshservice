import { helper } from '@ember/component/helper';

export default helper(function lookupInMap([map, key]) {
  return map?.[key];
});

//This helper allows you to look up a value in a map (object) by its key.
//Examample- if a map is { foo.name: 'bar', baz: 42 } and the key is 'foo.name', it will return 'bar'.
//This is useful for accessing properties in objects or maps where the key is dynamic and has extra characters like dots or spaces,and where it can be accessed by square bracket notation.
//Usage: {{lookup map key}}
