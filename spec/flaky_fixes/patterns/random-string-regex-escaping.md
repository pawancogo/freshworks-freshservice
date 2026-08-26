# Random String Regex Escaping
**Contributor**: arul pragasam (PR #38838)

**Symptom**: `RegexpError: nested *?+` when asserting response bodies against random Faker strings that happen to contain special characters.

**Before:**
```ruby
response.body.should =~ /#{component.data_set.keys[0]}/
```

**After:**
```ruby
response.body.should =~ /#{Regexp.escape(CGI.escapeHTML(component.data_set.keys[0]))}/
```

**Why**: Randomly generated strings might include regex quantifiers or special characters (like `?`, `*`, `+`). Wrapping them in `Regexp.escape` ensures they are treated as literal matches.

---


