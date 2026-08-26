# frozen_string_literal: true

class Redis
	module Connection
		class Hiredis
			READONLY_ERROR = "READONLY You can't write against a read only slave."
			READONLY_MESSAGE = "A write operation was issued to an RDS slave node."
			
			def read
				reply = @connection.read
				if reply.is_a?(RuntimeError)
					if reply.message.strip == READONLY_ERROR
						raise BaseConnectionError
					else
						reply = CommandError.new(reply.message) 
					end
				end
				reply
			rescue BaseConnectionError
				raise ConnectionError, READONLY_MESSAGE
			rescue Errno::EAGAIN
				raise TimeoutError
			rescue RuntimeError => err
				raise ProtocolError.new(err.message)
			end
		end
	end
end