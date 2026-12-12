#!/bin/bash

CONF=$AGATE_HOME/conf/application-prod.yml

# Replace every occurrence of search with value in application-prod.yml, literally: both go through
# ENVIRON and index(), so any character in them (, / | & \) is written as is.
replace_literal () {
	S="$1" V="$2" awk '{
		s = $0; out = ""
		while ((i = index(s, ENVIRON["S"])) > 0) {
			out = out substr(s, 1, i - 1) ENVIRON["V"]
			s = substr(s, i + length(ENVIRON["S"]))
		}
		print out s
	}' "$CONF" > /tmp/application-prod.yml && mv -f /tmp/application-prod.yml "$CONF"
}

# Set "key:" under the top-level "section:" to value, as a YAML single-quoted scalar, so values with
# ": ", " #" or quotes stay one string.
set_yaml_value () {
	S="$1" K="$2" V="'${3//\'/\'\'}'" awk '
		/^[^ \t#]/ { insec = (index($0, ENVIRON["S"] ":") == 1) }
		insec && match($0, "^[ \t]+" ENVIRON["K"] ":") { print substr($0, 1, RLENGTH) " " ENVIRON["V"]; next }
		{ print }
	' "$CONF" > /tmp/application-prod.yml && mv -f /tmp/application-prod.yml "$CONF"
}

# Legacy parameters
if [ -n "$MONGO_PORT_27017_TCP_ADDR" ]
then
	MONGO_HOST=$MONGO_PORT_27017_TCP_ADDR
fi
if [ -n "$MONGO_PORT_27017_TCP_PORT" ]
then
  MONGO_PORT=$MONGO_PORT_27017_TCP_PORT
fi

# Configure administrator password
adminpw=$(java -jar /usr/share/agate/tools/lib/obiba-password-hasher-*-cli.jar "$AGATE_ADMINISTRATOR_PASSWORD")
cat $AGATE_HOME/conf/shiro.ini | sed -e "s|^administrator\s*=.*,|administrator=\"$adminpw\",|" > /tmp/shiro.ini && \
    mv /tmp/shiro.ini $AGATE_HOME/conf/shiro.ini

# Configure MongoDB
if [ -n "$MONGODB_URI" ]
then
	replace_literal localhost:27017/agate "$MONGODB_URI"
elif [ -n "$MONGO_HOST" ]
	then
  MGP=27017
	if [ -n "$MONGO_PORT" ]
	then
		MGP=$MONGO_PORT
	fi
	MGDB=agate
	if [ -n "$MONGO_DB" ]
	then
		MGDB=$MONGO_DB
	fi
	MGURI="$MONGO_HOST:$MGP"
	if [ -n "$MONGO_USER" ] && [ -n "$MONGO_PASSWORD" ]
	then
		MGURI="$MONGO_USER:$MONGO_PASSWORD@$MGURI/$MGDB?authSource=admin"
	else
		MGURI="$MGURI/$MGDB"
	fi
	replace_literal localhost:27017/agate "$MGURI"
fi

# Configure ReCaptcha
if [ -n "$RECAPTCHA_SITE_KEY" -a -n "$RECAPTCHA_SECRET_KEY" ]
	then
	set_yaml_value recaptcha secret "$RECAPTCHA_SECRET_KEY"
	set_yaml_value client reCaptchaKey "$RECAPTCHA_SITE_KEY"
fi
