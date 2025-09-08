classdef private_MokuMultiInstrument < private_Moku
    % MokuMultiInstrument(IpAddr)
    % Driver class for the Moku:MultiInstrument
    %
    % MokuMultiInstrument Methods:
    %   set_connections  - set_connections
    %   set_frontend  - set_frontend
    %   set_output  - set_output
    %   set_dio  - set_dio
    %   sync  - sync
    %   get_connections  - get_connections
    %   get_instruments  - get_instruments
    %   get_frontend  - get_frontend
    %   get_output  - get_output
    %   get_dio  - get_dio
    %
    % See also moku
    
    properties (SetAccess = private)
        PlatformID
    end
    
    methods
        
        function obj = private_MokuMultiInstrument(IpAddr, PlatformID, force_connect, ignore_busy, persist_state, read_timeout)
            
            if ~exist('PlatformID', 'var')
                throw('PlatformID is missing');
            else
                
                if ~isnumeric(PlatformID)
                    error("PlatformID shhould be a number")
                end
                
            end
            
            if ~exist('force_connect', 'var')
                force_connect = false;
            end
            
            if ~exist('ignore_busy', 'var')
                ignore_busy = false;
            end
            
            if ~exist('persist_state', 'var')
                persist_state = true;
            end
            
            if ~exist('read_timeout', 'var')
                read_timeout = 30 * 1000;
            else
                
                if ~isnumeric(read_timeout)
                    error('Input must be a numeric, not a %s.', class(x))
                end
                
                read_timeout = read_timeout * 1000;
            end
            
            obj@private_Moku(IpAddr, force_connect, ignore_busy, persist_state, read_timeout);
            obj.PlatformID = PlatformID;
            obj.platform(obj.PlatformID);
        end
        
        function response = set_instrument(obj, slot_id, instrument, bs_path)
            % SET_CONNECTIONS - Set the instrument in a slot
            % SET_CONNECTIONS(slot_id, instrument)
            % PARAMETERS:
            %   slot_id: Slot to configure.
            %   instrument: Instrument to configure at a given slot.
            
            if ~exist('bs_path', 'var')
                bs_path = '';
            end
            
            if ~(1 <= slot_id <= obj.PlatformID)
                throw(obj.formatString('Invalid slot %d for platform %d', slot_id, obj.PlatformID));
            end
            
            place_holders = obj.get_instruments();
            
            for k = 1:numel(place_holders)
                entry = place_holders(k);
                
                if (strcmp(entry{1}, ""))
                    obj.load_instrument_resources(obj.formatString('%02d-000-%02d', obj.PlatformID, k - 1));
                end
                
            end
            
            response = instrument('', false, false, true, 0, slot_id, ...
                obj, 'bs_path', bs_path);
            
        end
        
        
        function response = set_connections(obj, connections)
            % SET_CONNECTIONS - Configure connections between slots
            % SET_CONNECTIONS(connections)
            % PARAMETERS:
            %   connections: List of map of source and destination points.
            params = struct('connections', connections);
            params = private_Moku.params_to_struct(params, {});
            response = obj.session.http_post('mim/set_connections', params);
        end
        
        function response = set_frontend(obj, channel, impedance, coupling, attenuation, varargin)
            % SET_FRONTEND - Configure the multi instrument mode frontend
            % SET_FRONTEND(channel, impedance, coupling, attenuation)
            % SET_FRONTEND(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   channel: Target channel
            %   impedance: Impedance, ['1MOhm', '50Ohm']
            %   coupling: Input Coupling, ['AC', 'DC']
            %   attenuation: Input attenuation., ['-14dB', '-20dB', '-40dB', '0dB', '14dB', '20dB', '40dB']
            params = struct('channel', channel,'impedance', impedance,'coupling', coupling,'attenuation', attenuation);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('mim/set_frontend', params);
        end
        
        function response = set_output(obj, channel, output_gain, varargin)
            % SET_OUTPUT - Configure the output relays
            % SET_OUTPUT(channel, output_gain)
            % SET_OUTPUT(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   channel: Target channel
            %   output_gain: Output Gain, ['0dB', '14dB']
            params = struct('channel', channel,'output_gain', output_gain);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('mim/set_output', params);
        end
        
        function response = set_dio(obj, varargin)
            % SET_DIO - Configure the Digital IO direction
            % SET_DIO()
            % SET_DIO(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   direction: List of DIO directions. 0 for In and 1 for Out, defaults to all 0's (In)
            %   direction_map: List of map of DIO directions
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('mim/set_dio', params);
        end
        
        function response = sync(obj)
            % SYNC - Synchronize the phase of internal oscillators and waveforms across all the instrument slots
            % SYNC()
            response = obj.session.http_get('mim/sync');
        end
        
        function response = get_connections(obj)
            % GET_CONNECTIONS - Get configured connections between all slots
            % GET_CONNECTIONS()
            response = obj.session.http_get('mim/get_connections');
        end
        
        function response = get_instruments(obj)
            % GET_INSTRUMENTS - Get configures instruments for all slots
            % GET_INSTRUMENTS()
            response = obj.session.http_get('mim/get_instruments');
        end
        
        function response = get_frontend(obj, channel)
            % GET_FRONTEND - Get the current multi instrument frontend configuration
            % GET_FRONTEND(channel)
            % PARAMETERS:
            %   channel: Target channel
            params = struct('channel', channel);
            params = private_Moku.params_to_struct(params, {});
            response = obj.session.http_post('mim/get_frontend', params);
        end
        
        function response = get_output(obj, channel)
            % GET_OUTPUT - Get the current output relay configuration
            % GET_OUTPUT(channel)
            % PARAMETERS:
            %   channel: Target channel
            params = struct('channel', channel);
            params = private_Moku.params_to_struct(params, {});
            response = obj.session.http_post('mim/get_output', params);
        end
        
        function response = get_dio(obj)
            % GET_DIO - Get the current DIO direction configuration
            % GET_DIO()
            response = obj.session.http_get('mim/get_dio');
        end
        
    end
end

