classdef private_MokuLockInAmp < private_Moku & private_MokuStreamInstrument
    % MokuLockInAmp(IpAddr)
    % Driver class for the Moku:LockInAmp
    %
    % MokuLockInAmp Methods:
    %   summary  - summary
    %   set_defaults  - set_defaults
    %   set_frontend  - set_frontend
    %   get_frontend  - get_frontend
    %   set_demodulation  - set_demodulation
    %   get_demodulation  - get_demodulation
    %   set_filter  - set_filter
    %   get_filter  - get_filter
    %   set_monitor  - set_monitor
    %   get_outputs  - get_outputs
    %   set_outputs  - set_outputs
    %   set_aux_output  - set_aux_output
    %   get_aux_output  - get_aux_output
    %   set_gain  - set_gain
    %   get_gain  - get_gain
    %   set_polar_mode  - set_polar_mode
    %   get_polar_theta_range  - get_polar_theta_range
    %   set_pll  - set_pll
    %   get_pll  - get_pll
    %   use_pid  - use_pid
    %   set_by_frequency  - set_by_frequency
    %   pll_reacquire  - pll_reacquire
    %   set_trigger  - set_trigger
    %   set_timebase  - set_timebase
    %   set_hysteresis  - [[deprecated]]set_hysteresis
    %   enable_rollmode  - enable_rollmode
    %   get_data  - get_data
    %   save_high_res_buffer  - save_high_res_buffer
    %   set_acquisition_mode  - set_acquisition_mode
    %   get_samplerate  - get_samplerate
    %   get_acquisition_mode  - get_acquisition_mode
    %   get_timebase  - get_timebase
    %   logging_progress  - logging_progress
    %   start_logging  - start_logging
    %   stop_logging  - stop_logging
    %   start_streaming  - start_streaming
    %   stop_streaming  - stop_streaming
    %   get_stream_status  - get_stream_status
    %   get_chunk  - get_chunk
    %   get_stream_data  - get_stream_data
    %
    % See also moku
    
    properties (Constant)
        id = 8;
    end
    
    properties (SetAccess = private)
        slot_id = 1;
    end
    
    methods
        
        function obj = private_MokuLockInAmp(IpAddr, force_connect, ...
                ignore_busy, persist_state, read_timeout, slot_id, multi_instrument, varargin)
            
            if ~exist('IpAddr', 'var')
                IpAddr = '';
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
            
            if ~exist('multi_instrument', 'var')
                multi_instrument = private_MokuMultiInstrument.empty;
            end
            
            mimInited = ~isempty(multi_instrument);
            
            if ~mimInited && isempty(IpAddr)
                error('IpAddr cannot be empty');
            end
            
            obj@private_Moku(IpAddr, force_connect, ignore_busy, persist_state, read_timeout, mimInited);
            obj@private_MokuStreamInstrument(IpAddr);
            
            if ~mimInited
                obj.load_instrument_resources('01-000');
                obj.load_instrument_resources(obj.formatString('01-%03d-00', obj.id));
            else
                obj.slot_id = slot_id;
                obj.session = multi_instrument.session;
                obj.FirmwareVersion = multi_instrument.FirmwareVersion;
                obj.Hardware = multi_instrument.Hardware;
                obj.Bitstreams = multi_instrument.Bitstreams;
                obj.load_instrument_resources(obj.formatString('%02d-%03d-%02d', multi_instrument.PlatformID, obj.id, obj.slot_id - 1));
                obj.session.http_get(obj.formatString('slot%d/lockinamp', obj.slot_id));
            end
            
            obj.configureStreaming(obj.FirmwareVersion);
            
        end
        
        function response = summary(obj)
            % SUMMARY - Returns a short summary of current instrument state
            % SUMMARY()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/summary', obj.slot_id));
        end
        
        function response = set_defaults(obj)
            % SET_DEFAULTS - Set the Lock In Amplifier to sane defaults.
            % SET_DEFAULTS()
            params = [];
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_defaults', obj.slot_id), params);
        end
        
        function response = set_frontend(obj, channel, coupling, impedance, attenuation, varargin)
            % SET_FRONTEND - Configures gain, coupling and termination for each channel.
            % SET_FRONTEND(channel, coupling, impedance, attenuation)
            % SET_FRONTEND(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   channel: Target channel
            %   coupling: Input Coupling, ['AC', 'DC']
            %   impedance: Impedance, ['1MOhm', '50Ohm']
            %   attenuation: Input attenuation., ['-14dB', '-20dB', '-40dB', '0dB', '14dB', '20dB', '40dB']
            params = struct('channel', channel,'coupling', coupling,'impedance', impedance,'attenuation', attenuation);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_frontend', obj.slot_id), params);
        end
        
        function response = get_frontend(obj, channel)
            % GET_FRONTEND - Get gain, coupling and termination for each channel.
            % GET_FRONTEND(channel)
            % PARAMETERS:
            %   channel: Target channel
            params = struct('channel', channel);
            params = private_Moku.params_to_struct(params, {});
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/get_frontend', obj.slot_id), params);
        end
        
        function response = set_demodulation(obj, mode, varargin)
            % SET_DEMODULATION - Configure the demodulation stage.
            % SET_DEMODULATION(mode)
            % SET_DEMODULATION(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   mode: Demodulation mode, ['Internal', 'External', 'ExternalPLL', 'None']
            %   frequency: Demodulation signal frequency
            %   phase: Demodulation signal phase
            params = struct('mode', mode);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_demodulation', obj.slot_id), params);
        end
        
        function response = get_demodulation(obj)
            % GET_DEMODULATION - Get the demodulation stage.
            % GET_DEMODULATION()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_demodulation', obj.slot_id));
        end
        
        function response = set_filter(obj, corner_frequency, varargin)
            % SET_FILTER - Set the low-pass filter parameters.
            % SET_FILTER(corner_frequency)
            % SET_FILTER(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   corner_frequency: Corner frequency of low-pass filter
            %   slope: Low-pass filter slope
            params = struct('corner_frequency', corner_frequency);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_filter', obj.slot_id), params);
        end
        
        function response = get_filter(obj)
            % GET_FILTER - Get the low-pass filter parameters.
            % GET_FILTER()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_filter', obj.slot_id));
        end
        
        function response = set_monitor(obj, monitor_channel, source, varargin)
            % SET_MONITOR - Select the point inside the lock-in amplifier to monitor.
            % SET_MONITOR(monitor_channel, source)
            % SET_MONITOR(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   monitor_channel: Monitor channel
            %   source: Monitor channel source., ['None', 'Input1', 'ISignal', 'QSignal', 'MainOutput', 'AuxOutput', 'Input2', 'Demod']
            params = struct('monitor_channel', monitor_channel,'source', source);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_monitor', obj.slot_id), params);
        end
        
        function response = get_outputs(obj)
            % GET_OUTPUTS - Get the main (Channel 1) and auxiliary (Channel 2) output signals of the Lock-In.
            % GET_OUTPUTS()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_outputs', obj.slot_id));
        end
        
        function response = set_outputs(obj, main, aux, varargin)
            % SET_OUTPUTS - Configures the main (Channel 1) and auxiliary (Channel 2) output signals of the Lock-In.
            % SET_OUTPUTS(main, aux)
            % SET_OUTPUTS(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   main: Configure main output., ['X', 'Y', 'R', 'Theta', 'Offset', 'None']
            %   aux: Configure aux output., ['Y', 'Theta', 'Demod', 'Aux', 'Offset', 'None']
            %   main_offset: Main output offset
            %   aux_offset: Auxilary output offset
            params = struct('main', main,'aux', aux);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_outputs', obj.slot_id), params);
        end
        
        function response = set_aux_output(obj, frequency, amplitude, varargin)
            % SET_AUX_OUTPUT - Configure local oscillator output.
            % SET_AUX_OUTPUT(frequency, amplitude)
            % SET_AUX_OUTPUT(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   frequency: Aux Oscillator frequency
            %   amplitude: Aux Oscillator amplitude
            params = struct('frequency', frequency,'amplitude', amplitude);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_aux_output', obj.slot_id), params);
        end
        
        function response = get_aux_output(obj)
            % GET_AUX_OUTPUT - Get local oscillator output.
            % GET_AUX_OUTPUT()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_aux_output', obj.slot_id));
        end
        
        function response = set_gain(obj, main, aux, varargin)
            % SET_GAIN - Sets the gain stage to be on the specified lock-in channel, and configures its gain.
            % SET_GAIN(main, aux)
            % SET_GAIN(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   main: Main channel gain
            %   aux: Auxilary channel gain
            %   main_invert: Invert main channel gain
            %   aux_invert: Invert auxilary channel gain
            %   main_gain_range: Main Gain Range(Only on Pro)
            %   aux_gain_range: Aux Gain Range(Only on Pro)
            params = struct('main', main,'aux', aux);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_gain', obj.slot_id), params);
        end
        
        function response = get_gain(obj)
            % GET_GAIN - Gets the gain stage to be on the specified lock-in channel, and configures its gain.
            % GET_GAIN()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_gain', obj.slot_id));
        end
        
        function response = set_polar_mode(obj, range, varargin)
            % SET_POLAR_MODE - Sets the Rect-to-polar conversion range for r theta mode.
            % SET_POLAR_MODE(range)
            % SET_POLAR_MODE(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   range: Polar range., ['2Vpp', '7.5mVpp', '25uVpp']
            params = struct('range', range);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_polar_mode', obj.slot_id), params);
        end
        
        function response = get_polar_theta_range(obj)
            % GET_POLAR_THETA_RANGE - Gets the Rect-to-polar conversion range for r theta mode.
            % GET_POLAR_THETA_RANGE()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_polar_theta_range', obj.slot_id));
        end
        
        function response = set_pll(obj, varargin)
            % SET_PLL - Configure PLL parameters
            % SET_PLL()
            % SET_PLL(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   auto_acquire: Auto acquires frequency
            %   frequency: External PLL frequency(when auto_acquire is false)
            %   frequency_multiplier: Frequency multiplier
            %   bandwidth: Bandwidth., ['1Hz', '10Hz', '100Hz', '1kHz', '10kHz', '100kHz', '1MHz']
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_pll', obj.slot_id), params);
        end
        
        function response = get_pll(obj)
            % GET_PLL - Get current PLL configuration
            % GET_PLL()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_pll', obj.slot_id));
        end
        
        function response = use_pid(obj, channel, varargin)
            % USE_PID - Enable PID for main or auxilary channels
            % USE_PID(channel)
            % USE_PID(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   channel: Target LIA channel., ['Off', 'Main', 'Aux']
            params = struct('channel', channel);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/use_pid', obj.slot_id), params);
        end
        
        function response = set_by_frequency(obj, varargin)
            % SET_BY_FREQUENCY - Configure the selected PID controller using crossover frequencies.
            % SET_BY_FREQUENCY()
            % SET_BY_FREQUENCY(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   prop_gain: Proportional gain factor, [-60dB, 60dB]
            %   int_crossover: Integrator crossover frequency, [31.25e-3Hz, 312.5e3Hz]
            %   diff_crossover: Differentiator crossover frequency, [312.5e-3Hz, 3.125e6Hz]
            %   int_saturation: Integrator gain saturation, [-60dB, 60dB]
            %   diff_saturation: Differentiator gain saturation, [-60dB, 60dB]
            %   invert: Invert PID
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_by_frequency', obj.slot_id), params);
        end
        
        function response = pll_reacquire(obj)
            % PLL_REACQUIRE - Reacquire PLL
            % PLL_REACQUIRE()
            params = [];
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/pll_reacquire', obj.slot_id), params);
        end
        
        function response = set_trigger(obj, varargin)
            % SET_TRIGGER - Sets trigger source and parameters.
            % SET_TRIGGER()
            % SET_TRIGGER(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   type: Trigger type, ['Edge', 'Pulse']
            %   level: Trigger level, [-5V, 5V]  (defaults to 0)
            %   mode: Trigger mode, ['Auto', 'Normal']
            %   edge: Which edge to trigger on. In Pulse Width modes this specifies whether the pulse is positive (rising) or negative (falling), with the 'both' option being invalid, ['Rising', 'Falling', 'Both']
            %   polarity: Trigger pulse polarity (Pulse mode only), ['Positive', 'Negative']
            %   width: Width of the trigger pulse (Pulse mode only), [26e-3Sec, 10Sec]  (defaults to 0.0001)
            %   width_condition: Trigger pulse width condition (pulse mode only), ['GreaterThan', 'LessThan']
            %   nth_event: The number of trigger events to wait for before triggering, [0, 65535]  (defaults to 1)
            %   holdoff: The duration to hold-off Oscilloscope trigger post trigger event, [1e-9Sec, 10Sec]  (defaults to 0)
            %   hysteresis:  Absolute hysteresis around trigger.
            %   auto_sensitivity: Configure auto or manual hysteresis for noise rejection.
            %   noise_reject: Configure the Oscilloscope with a small amount of hysteresis to prevent repeated triggering due to noise
            %   hf_reject: Configure the trigger signal to pass through a low pass filter to smooths out the noise
            %   source: Trigger Source, ['ProbeA', 'ProbeB', 'ProbeC', 'ProbeD']
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_trigger', obj.slot_id), params);
        end
        
        function response = set_timebase(obj, t1, t2, varargin)
            % SET_TIMEBASE - Set the left- and right-hand span for the time axis. Units are seconds relative to the trigger point.
            % SET_TIMEBASE(t1, t2)
            % SET_TIMEBASE(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   t1: Time from the trigger point to the left of screen. This may be negative (trigger on-screen) or positive (trigger off the left of screen).
            %   t2: Time from the trigger point to the right of screen. (Must be a positive number, i.e. after the trigger event)
            params = struct('t1', t1,'t2', t2);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_timebase', obj.slot_id), params);
        end
        
        function response = set_hysteresis(obj, hysteresis_mode, varargin)
            % SET_HYSTERESIS - Configures the hysteresis around trigger point.
            % SET_HYSTERESIS(hysteresis_mode)
            % SET_HYSTERESIS(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   hysteresis_mode: Trigger sensitivity hysteresis mode, ['Absolute', 'Relative']
            %   value: Hysteresis around trigger
            params = struct('hysteresis_mode', hysteresis_mode);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_hysteresis', obj.slot_id), params);
        end
        
        function response = enable_rollmode(obj, varargin)
            % ENABLE_ROLLMODE - Enable/Disable roll mode.
            % ENABLE_ROLLMODE()
            % ENABLE_ROLLMODE(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   roll: Enable roll
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/enable_rollmode', obj.slot_id), params);
        end
        
        function response = get_data(obj, varargin)
            % GET_DATA - Get 1 frame of the data from the instrument
            % GET_DATA()
            % GET_DATA(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   timeout: Wait for n seconds to receive a data frame, Seconds (defaults to 60)
            %   wait_reacquire: Wait until new dataframe is reacquired
            %   wait_complete: Wait until entire frame is available
            %   measurements: When True, includes available measurements for each channel
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/get_data', obj.slot_id), params);
        end
        
        function response = save_high_res_buffer(obj, varargin)
            % SAVE_HIGH_RES_BUFFER - Save deep memory data frame to a file
            % SAVE_HIGH_RES_BUFFER()
            % SAVE_HIGH_RES_BUFFER(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   comments: Optional comments to be included
            %   timeout: Wait for n seconds before trigger event happens to save the buffer, Seconds (defaults to 60)
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/save_high_res_buffer', obj.slot_id), params);
        end
        
        function response = set_acquisition_mode(obj, varargin)
            % SET_ACQUISITION_MODE - Set acquisition mode
            % SET_ACQUISITION_MODE()
            % SET_ACQUISITION_MODE(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   mode: Acquisition Mode, ['Normal', 'Precision', 'DeepMemory', 'PeakDetect']
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/set_acquisition_mode', obj.slot_id), params);
        end
        
        function response = get_samplerate(obj)
            % GET_SAMPLERATE - Get current sample rate
            % GET_SAMPLERATE()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_samplerate', obj.slot_id));
        end
        
        function response = get_acquisition_mode(obj)
            % GET_ACQUISITION_MODE - Get acquisition mode
            % GET_ACQUISITION_MODE()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_acquisition_mode', obj.slot_id));
        end
        
        function response = get_timebase(obj)
            % GET_TIMEBASE - Get the current left- and right-hand span for the time axis.
            % GET_TIMEBASE()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/get_timebase', obj.slot_id));
        end
        
        function response = logging_progress(obj)
            % LOGGING_PROGRESS - Returns current logging state. Among available data, 'time_to_end' gives the estimated time remaining or 'time_to_start' gives the time remaining to start the requested session
            % LOGGING_PROGRESS()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/logging_progress', obj.slot_id));
        end
        
        function response = start_logging(obj, varargin)
            % START_LOGGING - Start the data logging session to file. The Moku’s internal file system is volatile and will be wiped when the Moku is turned off. If you want your data logs to persist  move them to a permanent storage location before powering your Moku off.
            % START_LOGGING()
            % START_LOGGING(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   strict: Disable all implicit conversions and coercions.
            %   duration: Duration to log for, Sec (defaults to 60)
            %   delay: Delay the start by , Sec (defaults to 0)
            %   trigger_source: Trigger source
            %   trigger_level: Trigger source level
            %   file_name_prefix: Optional file name prefix
            %   comments: Optional comments to be included
            %   mode: Acquisition Mode, ['Normal', 'Precision', 'DeepMemory', 'PeakDetect']
            %   rate: Acquisition rate
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/start_logging', obj.slot_id), params);
        end
        
        function response = stop_logging(obj)
            % STOP_LOGGING - Stops the current instrument data logging session.
            % STOP_LOGGING()
            response = obj.session.http_get(obj.formatString('slot%d/lockinamp/stop_logging', obj.slot_id));
        end
        
        function response = start_streaming(obj, varargin)
            % START_STREAMING - Start the data streaming session.
            % START_STREAMING()
            % START_STREAMING(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   duration: Duration to stream for, Sec (defaults to undefined)
            %   mode: Acquisition Mode, ['Normal', 'Precision', 'DeepMemory', 'PeakDetect']
            %   rate: Acquisition rate
            %   trigger_source: Trigger source
            %   trigger_level: Trigger source level
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/start_streaming', obj.slot_id), params);
            obj.update_stream_id(response.stream_id);
        end
        
        function response = stop_streaming(obj)
            % STOP_STREAMING - Stops the current instrument data logging session.
            % STOP_STREAMING()
            params = private_Moku.params_to_struct({}, {});
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/stop_streaming', obj.slot_id), params);
            obj.update_stream_id([]);
            obj.destroy();
        end
        
        function response = get_chunk(obj)
            % GET_CHUNK - Stops the current instrument data logging session.
            % GET_CHUNK()
            
            message = '';
            if isempty(obj.streamId)
                error("No active streaming session, start a streaming session using start_streaming()")
            end
            formatter_id = strcat('logformat', num2str(obj.slot_id-1));
            params = struct('stream_id', struct(obj.streamId, struct('topic', formatter_id)));
            params = private_Moku.params_to_struct(params, {});
            [output, result] = obj.session.http_post_v2_raw('get_chunk', params);
            
            if result.status.value ~= 200
                error("Error fetching stream" + result.status.value);
            end
            
            try
                message = jsondecode(output);
                error("Error occurred in get_chunk, " + message.error)
            catch ME
                
                if ~isempty(message)
                    rethrow(ME);
                end
                
                response = output;
            end
            
        end
        
        function response = get_stream_status(obj)
            % GET_STREAM_STATUS - Get the streaming session status.
            % GET_STREAM_STATUS()
            params = private_Moku.params_to_struct({}, {});
            response = obj.session.http_post(obj.formatString('slot%d/lockinamp/get_stream_status', obj.slot_id), params);
        end
        
    end
    
end
