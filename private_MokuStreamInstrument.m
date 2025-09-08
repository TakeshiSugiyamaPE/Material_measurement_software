classdef private_MokuStreamInstrument < handle
    
    properties (SetAccess = private)
        streamId;
        ipAddress;
        tcpPort;
        tcpClient;
        command;
        isRunning = false;
        compatCLIVersion;
    end
    
    methods (Static, Access = private)
        
        function port = getAvailableTCPPort()
            sock = java.net.ServerSocket(0, 1);
            port = sock.getLocalPort();
            sock.close();
            clear sock;
        end
        
        function version = getCompatibleCliVersion(fwVer)
            defaultFw = 585;
            fwSet = {580, 585};
            cliVerSet = {[2, 1, 0], [2, 2, 1]};
            compatMatrix = containers.Map(fwSet, cliVerSet);
            if compatMatrix.isKey(fwVer)
                version = compatMatrix(fwVer);
            else
                version = compatMatrix(defaultFw);
            end
        end
        
    end
    
    methods (Access = protected)
        
        function destroy(obj)
            obj.isRunning = false;
            clear obj.tcpClient;
        end
        
        function obj = update_stream_id(obj, stream_id)
            obj.streamId = stream_id;
        end
        
        function obj = configureStreaming(obj, firmwareVersion)
            obj.compatCLIVersion = obj.getCompatibleCliVersion(firmwareVersion);
        end
        
        
    end
    
    methods (Hidden = true, Access = private)
        
        function runCommand(~, command)
            
            if isunix || ismac
                bgCommand = [command ' &'];
            elseif ispc
                bgCommand = ['START /B ' command];
            end
            
            system(bgCommand);
        end
        
        function obj = startTcpClient(obj)
            retryMax = 5;
            retryCount = 0;
            
            while retryCount <= retryMax
                
                try
                    
                    if retryCount == retryMax
                        error("Error occurred while starting the streaming conversion.");
                    end
                    
                    retryCount = retryCount + 1;
                    obj.tcpClient = tcpclient('localhost', obj.tcpPort, 'ConnectTimeout', 30);
                    break;
                catch
                    java.lang.Thread.sleep(10);
                end
                
            end
            
        end
        
        function obj = launchMokuCLI(obj, target)
            
            obj.command = check_mokucli_version(obj.compatCLIVersion(1), ...
                obj.compatCLIVersion(2), obj.compatCLIVersion(3));
            % ip option
            ipOption = sprintf('--ip-address=%s', obj.ipAddress);
            
            % stream_id option
            sidOption = sprintf('--stream-id=%s', obj.streamId);
            
            % target option
            targetOption = sprintf('--target=%s', target);
            
            % convert command
            stream_cmd = sprintf('%s stream %s %s %s', obj.command, ipOption, sidOption, targetOption);
            
            obj.runCommand(stream_cmd);
            
            obj.isRunning = true;
            
        end
        
    end
    
    methods
        
        function obj = private_MokuStreamInstrument(ipAddress)
            obj.ipAddress = ipAddress;
        end
        
        function data = get_stream_data(obj)
            data = {};
            
            if obj.isRunning
                
                while true
                    
                    if obj.tcpClient.NumBytesAvailable > 0
                        line = obj.tcpClient.readline();
                        
                        if line == "EOS"
                            error('End of stream')
                        else
                            data = jsondecode(line);
                            break;
                        end
                        
                    else
                        java.lang.Thread.sleep(10);
                    end
                    
                end
                
            else
                
                if isempty(obj.streamId)
                    error("No active streaming session, start a streaming session using start_streaming()")
                end
                
                obj.tcpPort = obj.getAvailableTCPPort();
                obj.launchMokuCLI(num2str(obj.tcpPort));
                obj.startTcpClient();
                
                data = obj.get_stream_data();
            end
            
        end
        
        function stream_to_file(obj, fileName)
            
            if ~exist('fileName', 'var')
                timeStamp = datestr(now, 'ddmmyyyyHHMMSS');
                fileName = sprintf("Stream_%s.csv", timeStamp);
            end
            
            if ~obj.isRunning
                
                if isempty(obj.streamId)
                    error("No active streaming session, start a streaming session using start_streaming()")
                end
                
                obj.launchMokuCLI(fileName);
            end
            
        end
        
        function obj = delete(obj)
            obj.destroy();
        end
        
    end
    
end
