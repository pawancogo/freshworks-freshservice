# frozen_string_literal: true

require 'openssl'

# As https://docs.openssl.org/3.0/man3/SSL_CTX_set_options/#notes
# describes about `SSL_OP_IGNORE_UNEXPECTED_EOF`:
#
# Some TLS implementations do not send the mandatory close_notify alert
# on shutdown. If the application tries to wait for the close_notify
# alert but the peer closes the connection without sending it, an error
# is generated. When this option is enabled the peer does not need to
# send the close_notify alert and a closed connection will be treated as
# if the close_notify alert was received.
#
OpenSSL::SSL::SSLContext::DEFAULT_PARAMS[:options] |= OpenSSL::SSL::OP_IGNORE_UNEXPECTED_EOF
