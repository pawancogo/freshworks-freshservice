# Window Objects in Ember Application

This file is intended to contain the list of all custom Window object variables that are either created in Legacy App & being used in Ember to commonly share the data between the two pages, or created inside Ember app for some purpose.


<< Created during Ember App's base setup >>

- **ACCOUNT_ATTRIBUTES**: Added to have account information like id, name, features, date_format, time_format, language etc.. in Ember application. Created/set in `ember/index.html.erb`
- **USER_ATTRIBUTES**: Added to have user information like id, name, email, language, groups,
timezone, privileges etc.. in Ember application. Created/set in `ember/index.html.erb`
- **RTS** : Gets added by the RTS script file. Created/set during the injection of RTS script.
- tba



<<< Newly introduced ones goes here >>>

### ( DD MMM YYYY )
- <window variable name> : <description>


### ( 31 Jan 2025 )
- **WorkspaceStrategiesUtils**: Added to share some utils and constants for determining the
strategy based on the account mode for all modules. Created on the legacy side and being consumed inside Ember application

