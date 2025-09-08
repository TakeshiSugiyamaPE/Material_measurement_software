classdef private_Moku < handle
    % MOKU-MATLAB
    %
    % To run an instrument on your Moku, create an instance of the
    % relevant Moku instrument using your device's IP address.
    % For example:
    %
    %   i = MokuOscilloscope('192.168.0.10');
    %   i.set_timebase(-1e-3,1e-3);
    %   data = i.get_data();
    %
    % See also
    %   MokuArbitraryWaveformGenerator
    %   MokuFrequencyResponseAnalyzer
    %   MokuDatalogger
    %   MokuOscilloscope
    %   MokuPhasemeter
    %   MokuPIDController
    %   MokuSpectrumAnalyzer
    %   MokuWaveformGenerator
    %
    % For detailed documentation and example scripts please visit:
    % https://apis.liquidinstruments.com/
    
    properties (Constant)
        COMPAT_FW = 600
        SUPPORTED_PROXY_VERSION = 1
        BASE_URL = 'https://updates.liquidinstruments.com/static/'
    end
    
    properties (SetAccess = protected)
        Instrument
        FirmwareVersion
        Hardware
        Bitstreams
        session
    end
    
    properties (SetAccess = private)
        HwDir = struct('mokulab','moku20','mokupro','mokupro',...
            'mokugo','mokugo')
    end
    
    methods (Static, Hidden = false, Access = public)
        
        function formattedString = formatString(formatter, varargin)
            formattedString = convertStringsToChars(sprintf(formatter, varargin{:}));
        end
        
        function chksum = get_remote_checksum(fw)
            data_file = strcat('mokudata-', int2str(fw), '.md5');
            chksum_url = strcat(private_Moku.BASE_URL, data_file);
            [output, extras] = urlread2(chksum_url, 'GET', '');
            
            if extras.status.value == 200
                response = split(output);
                chksum = response{1};
            else
                error('Cannot find instrument bitstreams for firmware version %d on the server', fw);
            end
            
        end
        
        function data_path = get_data_dir()
            
            MOKU_DATA_PATH = getenv('MOKU_DATA_PATH');
            
            if length(MOKU_DATA_PATH)
                data_path = MOKU_DATA_PATH;
            else
                % Should be able to use toolboxdir but it looks like that
                % doesn't work for user-local toolboxes, which is the default
                % for recent versions.
                %{
                moku_path = which('Moku')
                path_segs = split(moku_path, filesep)
                path_segs = path_segs(1:end - 1)
                base_path = join(path_segs, filesep)
                base_path = base_path{1}
                data_path = fullfile(base_path, 'data')
                %}
                data_path = '.\Waveguide_parameters\MokuSettingdata';
                if ~exist(data_path, 'dir')
                    mkdir(data_path)
                end
                
                %addpath(data_path);
            end
            
        end
        
        function chksum = save_local_checksum(fw, chksum)
            md5_path = fullfile(private_Moku.get_data_dir(), ...
                ['mokudata-' int2str(fw) '.md5']);
            fileID = fopen(md5_path, 'w');
            fwrite(fileID, chksum);
            fclose(fileID);
        end
        
        function chksum = get_local_checksum(fw)
            md5_path = fullfile(private_Moku.get_data_dir(), ...
                ['mokudata-' int2str(fw) '.md5']);
            
            if ~exist(md5_path, 'file')
                chksum = '';
            else
                chksum = fileread(md5_path);
            end
            
        end
        
        function download_instrument_data(fw)
            
            data_file = strcat('mokudata-', int2str(fw), '.tar');
            remote_chksum = private_Moku.get_remote_checksum(fw);
            
            data_dir = private_Moku.get_data_dir();
            
            target = fullfile(data_dir, data_file);
            data_url = strcat(private_Moku.BASE_URL, data_file);
            websave(target, data_url);
            
            local_chksum = Hash(target, 'File', 'MD5');
            
            if remote_chksum == local_chksum
                private_Moku.save_local_checksum(fw, local_chksum);
                untar(target, data_dir);
                delete(target);
                %addpath(genpath(data_dir));
                disp('Instrument data downloaded successfully');
            else
                disp('Cannot verify downloaded instruments, please try again.');
            end
            
        end
        
    end
    
    methods (Static, Hidden = true, Access = protected)
        
        function outargs = params_to_struct(args, kwargs)
            % This helper function concatenates args and kwargs into a
            % struct where args is a struct and kwargs is a cell array of
            % format {name,val,...} and has length n*2.
            x = kwargs;
            outargs = args;
            
            if ~isempty(x)
                % Check kwargs is correct length
                if mod(length(x), 2)
                    error('Invalid kwargs: must be list {name,val,...} of length n*2');
                end
                
                % Check kwargs name entries are strings
                if ~iscellstr(x(1:2:end))
                    error('Invalid names in name/val argument list');
                end
                
                % Append the kwarg names and values to the args struct
                for i = 1:2:(length(x))
                    outargs.(x{1, i}) = x{1, i + 1};
                end
                
            end
            
        end
        
    end
    
    methods
        % For now you can only connect via IP address
        function obj = private_Moku(IpAddr, force_connect, ignore_busy, persist_state, read_timeout, isMim)
            
            if ~exist('isMim', 'var')
                isMim = false;
            end
            
            if (~isMim)
                obj.session = Requests(IpAddr, read_timeout);
                obj.claim_ownership('force_connect', force_connect, 'ignore_busy', ignore_busy, ...
                    'persist_state', persist_state);
                description = obj.describe();
                
                if(~isfield(description, 'proxy_version') || str2double(description.proxy_version) < obj.SUPPORTED_PROXY_VERSION)
                    error('You are using an outdated version of the Moku firmware. Please update to the latest version through the Moku Desktop app.')
                end
                
                if (str2double(description.proxy_version) > obj.SUPPORTED_PROXY_VERSION)
                    error('The MATLAB client is incompatible with this firmware version. Please update to the latest version.')
                end
                
                obj.FirmwareVersion = description.firmware;
                obj.Hardware = strtrim(lower(erase(description.hardware, ':')));
                obj.Bitstreams = description.bitstreams;
            end
            
        end
        
        function response = platform(obj, platform_id)
            % PLATFORM()
            % platform - Configures the platform running on the Moku
            % upload bitstreams for empty slots
            obj.load_instrument_resources(obj.formatString('%02d-000', platform_id));
            
            for s = 0:platform_id - 1
                obj.load_instrument_resources(obj.formatString('%02d-000-%02d', platform_id, s));
            end
            
            response = obj.session.http_get(obj.formatString('moku/platform/%d', platform_id));
        end
        
        function response = claim_ownership(obj, varargin)
            % CLAIM_OWNERSHIP - None
            % CLAIM_OWNERSHIP()
            % CLAIM_OWNERSHIP(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   force_connect: Force connection to Moku disregarding any existing connections
            %   ignore_busy: Ignore the state of instrument including any in progress data logging sessions and proceed with the deployment
            %   persist_state: When true, tries to retain the previous state of the instrument(if available)
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('moku/claim_ownership', params);
        end
        
        function response = relinquish_ownership(obj)
            % RELINQUISH_OWNERSHIP - None
            % RELINQUISH_OWNERSHIP()
            params = [];
            response = obj.session.http_post('moku/relinquish_ownership', params);
        end
        
        function response = name(obj)
            % NAME - Get name of the Moku
            % NAME()
            response = obj.session.http_get('moku/name');
        end
        
        function response = serial_number(obj)
            % SERIAL_NUMBER - Get serial of the Moku
            % SERIAL_NUMBER()
            response = obj.session.http_get('moku/serial_number');
        end
        
        function response = summary(obj)
            % SUMMARY - Summary of the current state
            % SUMMARY()
            response = obj.session.http_get('moku/summary');
        end
        
        function response = describe(obj)
            % DESCRIBE - Describes the moku. Returns name, hardware model, firmware version
            % DESCRIBE()
            response = obj.session.http_get('moku/describe');
        end
        
        function response = calibration_date(obj)
            % CALIBRATION_DATE - Get the last calibration date
            % CALIBRATION_DATE()
            response = obj.session.http_get('moku/calibration_date');
        end
        
        function response = firmware_version(obj)
            % FIRMWARE_VERSION - Get current firmware version of the Moku
            % FIRMWARE_VERSION()
            response = obj.session.http_get('moku/firmware_version');
        end
        
        function response = get_power_supplies(obj)
            % GET_POWER_SUPPLIES - Get all available power supplies on the Moku hardware
            % GET_POWER_SUPPLIES()
            response = obj.session.http_get('moku/get_power_supplies');
        end
        
        function response = get_power_supply(obj, id)
            % GET_POWER_SUPPLY - Read Power supply of a specific ID
            % GET_POWER_SUPPLY(id)
            % PARAMETERS:
            %   id: ID of the power supply
            params = struct('id', id);
            params = private_Moku.params_to_struct(params, {});
            response = obj.session.http_post('moku/get_power_supply', params);
        end
        
        function response = set_power_supply(obj, id, varargin)
            % SET_POWER_SUPPLY - Configure a specific power supply channel (Once a load is connected, the power supply operates either at the set current or set voltage, whichever reaches the set point first)
            % SET_POWER_SUPPLY(id)
            % SET_POWER_SUPPLY(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   id: ID of the power supply to configure
            %   enable: Enable/Disable power supply
            %   voltage: Voltage set point
            %   current: Current set point
            params = struct('id', id);
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('moku/set_power_supply', params);
        end
        
        function response = get_external_clock(obj)
            % GET_EXTERNAL_CLOCK - Check if hardware is using an external reference clock
            % GET_EXTERNAL_CLOCK()
            response = obj.session.http_get('moku/get_external_clock');
        end
        
        function response = set_external_clock(obj, varargin)
            % SET_EXTERNAL_CLOCK - Enable/Disable external 10MHz external clock
            % SET_EXTERNAL_CLOCK()
            % SET_EXTERNAL_CLOCK(...,param1,val1,param2,val2,...)
            % PARAMETERS:
            %   enable: Switch between external and internal reference clocks
            params = struct();
            kwargs = varargin;
            params = private_Moku.params_to_struct(params, kwargs);
            response = obj.session.http_post('moku/set_external_clock', params);
        end
        
        function load_instrument_resources(obj, bitstream)
            
            % This helper function loads all relevant instrument resources
            % to the Moku's remote resource folder.
            bs_bar_name = [bitstream '.bar'];
            data_dir = obj.get_data_dir();
            hw_dir = obj.HwDir.(obj.Hardware);
            local_bs = strcat(data_dir, filesep, hw_dir, filesep, bs_bar_name);
            
            if ~exist(local_bs, 'file')
                error('Cannot find bitstream %s, please run moku_download(%d) to download instrument data', local_bs, obj.FirmwareVersion)
            end
            
            local_chksums =  jsondecode(fileread(strcat(data_dir, filesep, hw_dir, filesep, 'checksums.json')));
            local_bs_chksum = local_chksums.(matlab.lang.makeValidName(bs_bar_name));
            bs_exists = 0;
            if isfield(obj.Bitstreams, matlab.lang.makeValidName(bs_bar_name))
                remote_bs_chksum = obj.Bitstreams.(matlab.lang.makeValidName(bs_bar_name));
                bs_exists = local_bs_chksum == remote_bs_chksum;
            end
            
            if ~bs_exists
                obj.upload_file('bitstreams', local_bs);
            end
            
        end
        
        function response = upload_file(obj, target, file_path)
            %Upload files to bitstreams, ssd, logs, persist
            
            %type target: `string`, (bitstreams, ssd, logs, persist, media)
            %param target: Destination where the file should be uploaded to.
            
            %type file_name: `string`
            %param file_name: Name of the file to be uploaded
            
            %type data: `bytes`
            %param data: File content
            [~, name, ext] = fileparts(file_path);
            
            if exist(file_path, 'file')
                fh = fopen(file_path);
                data = fread(fh, inf, '*uint8')';
                fclose(fh);
                operation = strcat(target, '/upload/', [name, ext]);
                response = obj.session.http_post_raw(operation, data);
            else
                error(['Unable to locate resource: ' file_name])
            end
            
        end
        
        function response = list_files(obj, target)
            %List files at bitstreams, ssd, logs, persist, media
            
            %type target: `string`, (bitstreams, ssd, logs, persist, media)
            %:param target: Target directory to list files for
            
            response = obj.session.http_get([target '/list']);
        end
        
        function response = delete_file(obj, target, file_name)
            %Delete files from bitstreams, ssd, logs, persist, media
            
            %type target: `string`, (bitstreams, ssd, logs, persist, media)
            %:param target: Destination where the file should be uploaded to.
            
            %:type file_name: `string`
            %:param file_name: Name of the file to be deleted
            
            operation = strcat(target, '/delete/', file_name);
            response = obj.session.http_delete(operation);
        end
        
        function response = download_file(obj, target, file_name, local_path)
            %Download files from bitstreams, ssd, logs, persist, media
            %type target: `string`, (bitstreams, ssd, logs, persist, media)
            %:param target: Destination where the file should be downloaded from.
            %:type file_name: `string`
            %:param file_name: Name of the file to be downloaded
            %:type local_path: `string`
            %:param local_path: Local path to download the file
            if exist(local_path)
                error(['File already exists: ' local_path])
            else
                operation = strcat('http://', obj.session.IP, '/api/', target, '/download/', file_name);
                response = websave(local_path, operation);
                disp('File downloaded successfully!');
            end
            
        end
        
    end
    
end
