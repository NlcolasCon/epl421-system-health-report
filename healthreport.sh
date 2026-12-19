#! /bin/bash

#########################################################################################################################################
#																	#
#	EPL421	-  Assignment 2  -  healthreport.sh											#
#	Nicolas Constantinou            												#
#	healthreport.sh  -  Information collector of a Rocky Linux Machine								#
#	Description      -  Collects info of Rocky Linux machines and produces reports and history statistics				#
#	Execute Permissions  -  Any user												#
#	Command  -  ./healthreport.sh [collect/summarize] [--input [inputDir]] [--config [configFile]] --output [outputDir/outputFile]	#
#																	#
#########################################################################################################################################

#########################################################################################################################################
#																	#
#	Part A:		Information Collection												#
#	Command:	./healthreport.sh collect --config healthreport.conf --output reports/					#
#	Abstract:	Collects an instance/snapshot of the Rocky Linux system								#
#	Creates:	snapshop-YYYYMMDDTHHMMSSZ-PID.tsv inside output dir denoted with --output, no file overwrites			#
#			latest-report.txt overwrites latest report with this one, inside output dir denoted with --output		#
#	Use Frequency:	Can be used as a cron job for snapshot history collection							#
#	Config File:	Includes max values for which the script can safely function with, KEY=VALUE per line				#
#				Empty lines ignored											#
#				Lines starting with # ignored										#
#				Spaces surrounding = permitted										#
#				Utilizes CRLF format											#
#				Duplicate keys rejected											#
#				Unknown keys rejected											#
#				All values 0 - 100, except LOAD1_WARN=[non-negative number]						#
#				Inline comments, quoting, variable expansion not permitted						#
#	Data Collected:		_______________________________________________________________________________________________________	#
#				|Data		|	Source			|	Content					      |	#
#				|------------------------------------------------------------------------------------------------------	#
#				|Time		|	date			|	UTC and Unix timestamps			      |	#
#				|Hostname	|	hostname		|	Machine name				      |	#
#				|O.S.		|	/etc/os-release		|	ID & Version_ID				      |	#
#				|Uptime		|	/proc/uptime		|	Uptime of machine (1st field in seconds)      |	#
#				|Load		|	/proc/loadavg		|	Avg #procs Run/Ready/Wait last 1/5/15 mins    |	#
#				|RAM		|	/proc/meminfo		|	Virtual Mem Info, need MemTotal, MemAvailable |	#
#				|Swap		|	/proc/meminfo		|	SwapTotal, SwapFree			      |	#
#				|Space /	|	LC_ALL=C df -Pk /	|	Total,used,avail,% amt of disk for mount /    |	#
#				|Inodes /	|	LC_ALL=C df -Pi /	|	Total,used,free,% amt of inodes for mount /   |	#
#				-------------------------------------------------------------------------------------------------------	#
#																	#
#				RAM usage (%) = 100 * (MemTotal − MemAvailable) / MemTotal						#
#				Swap usage (%) = 100 * (SwapTotal − SwapFree) / SwapTotal						#
#																	#
#				Notes:		All mem and disk quantities are saved in KiB						#
#						Space and Inode percentages are saved without %						#
#						If SwapTotal=0 -> percentage is NA and state NOT_CONFIGURED				#
#						If any piece of data not collected, relevant data are seaved as NA			#
#						Floating Point numbers appear with . and percentages and load have 2 floating points	#
#	Snapshot Format:	key<TAB>value, 2 column, header is literally key<TAB>value						#
#				Writes all data collected, then the config file's data, then memory,swap,disk,inode,load,overall status #
#				Status: OK		- value<threshold								#
#					WARNING		- value>=threshold								#
#					UNKNOWN		- value NA									#
#					NOT_CONFIGURED	- only applicable for swap with zero total size					#
#				Overall:WARNING		- atleast 1 warning								#
#					UNKNOWN		- atleast 1 unknown								#
#					OK		- otherwise									#
#	latest-report Format:	Printed in the terminal and stored in latest-report.txt in dir denoted by --output (tee)		#
#				Contents:												#
#					SYSTEM HEALTH REPORT										#
#					Time: [time]											#
#					Host: [host]											#
#					OS: [os]											#
#					Uptime: [uptome in days, hh:mm:ss[								#
#					Scope: System information visible to this process						#
#																	#
#					Metric		Value	Warning Threshold	Status						#
#					RAM usage	[n.fp%]	[n.2fp%]		[status]					#
#					Swap usage	>>	>>			>>						#
#					Root disk	>>	>>			>>						#
#					Root inodes	>>	>>			>>						#
#					Load 1 min	[n.2fp]	[n.2fp]			>>						#
#																	#
#					Load averages: [n.2fp] / >> / >>								#
#					Overall status: [overall status]								#
#					Snapshot: [snapshot file name]									#	
#																	#
#########################################################################################################################################

#########################################################################################################################################
#                                                                                                                                       #
#        Part B:		Information Summarization										#
#        Command:	        ./healthreport.sh summarize --input reports/ --output summary.txt					#
#        Abstract:		Summarizes the history of snapshots collected in the input directory (reads only snapshot-*.tsv files   #
#        Creates:	        summary.txt overwrites the file denoted with --output, if it exists					#
#        Use Frequency:	        Can be used as a cron job for snapshot history summarization						#
#        Input Directory:	Contains snapshot-*.tsv files, created by the collect command                                           #
#        Output File:	        Contains the summary of the snapshots, overwrites if exists                                             #
#        Parsing Checks:        1. All lines have KEY<tab>VALUE format                                                                  #
#                               2. All required keys are present in each snapshot                                                       #
#                               3. No duplicate or unknown keys present                                                                 #
#                               4. All valuesare in correct format (NA invalid for threshols and timestamps)                            #  
#                               5. If any check fails, snapshot is ignored and its path and reason for failure are printed to stderr    #
#                               6. If no valid snapshots -> program ends with error code 1 and no summary file is created               #
#                                                                                                                                       #
#       Summary format:         In terminal and output file denoted by --output                                                         #
#                               After success:                                                                                          #
#                                                                                                                                       #
#                               SYSTEM HEALTH SUMMARY                                                                                   #
#                               Host: [hostname]                                                                                        #
#                               Valid snapshots: [number of valid snapshots]                                                            #
#                               Period: [oldest to newest timestamps]                                                                   #
#                               Metric  Valid   Min     Average Max     Warn    Unknown N/C                                             #
#                               RAM %   12      55.00   73.25   91.00   3       0       0                                               #
#                               Swap %                                                                                                  #
#                               Root disk %                                                                                             #
#                               Inodes %                                                                                                #
#                               Load 1 min                                                                                              #
#                                                                                                                                       #
#                               Maximum timestamps:                                                                                     #
#                               RAM%: 2026-10-06T10:20:00Z                                                                              #
#                               Swap%: 2026-10-06T10:10:00Z                                                                             #
#                               Root disk%: 2026-10-06T10:50:00Z                                                                        #
#                               Inodes %: 2026-10-06T10:30:00Z                                                                          #
#                               Load 1 min: 2026-10-06T10:00:00Z                                                                        #
#                                                                                                                                       #
#                               Overall snapshot states: OK=7, WARNING=4, UNKNOWN=1                                                     #
#                               Latest valid values: RAM=68.00%, Swap=10.00%, Disk=75.00%,                                              #
#                               Inodes=11.00%, Load1=0.65                                                                               #
#                               Skipped invalid files: 1                                                                                #
#                                                                                                                                       #
#                               After failure:                                                                                          #
#                               Error: No valid snapshots                                                                               #                       
#                                                                                                                                       #
#########################################################################################################################################

cleanup () {
        :
}
trap cleanup EXIT INT TERM HUP

function check_parameters (){
        if [ "$#" -lt 5 ]; then
                printf "Error: Not enough arguments provided\n" >&2
                return 1
        fi
        if [ "$#" -gt 5 ]; then
                printf "Error: Too many arguments provided\n" >&2
                return 1
        fi
        if [[ "$1" == "collect" ]]; then
                if [ "$2" != "--config" ] || [ ! -f "$3" ] || [ "$4" != "--output" ] || [ -z "$5" ]; then
                        printf "Wrong Formating\n\r" >&2
                        return 1
                else
                        parse_config_file "$@"
                        if [ "$?" -eq 1 ]; then
                                return 1
                        fi
                        collect "$@"
                        if [ "$?" -eq 1 ]; then
                                return 1
                        fi
                        return 0
                fi
                elif [[ "$1" == "summarize" ]]; then
                        if [ "$2" != "--input" ] || [ ! -d "$3" ] || [ "$4" != "--output" ] || [ -z "$5" ]; then
                                printf "Wrong Formating\n\r" >&2
                                return 1
                        else
                                summarize "$@"
                                if [ "$?" -eq 1 ]; then
                                        return 1
                                fi
                                return 0
                        fi
                else
                        printf "Usage: %s collect --config FILE --output DIR\n" "$0" >&2
                        return 1       
        fi
}

function parse_config_file () {

        declare -gA config
        local line key value
        local config_file="$3"

        while IFS= read -r line || [ -n "$line" ]; do

                line=${line%$'\r'}

                if [[ "$line" =~ ^[[:space:]]*$ ]]; then
                        continue
                fi

                if [[ "$line" =~ ^[[:space:]]*# ]]; then
                        continue
                fi

                if [[ "$line" != *"="* ]]; then
                        printf "Error: Invalid configuration line: %s\n" "$line" >&2
                        return 1
                fi

                key=${line%%=*}
                value=${line#*=}

                key="${key#"${key%%[![:space:]]*}"}"
                key="${key%"${key##*[![:space:]]}"}"
                value="${value#"${value%%[![:space:]]*}"}"
                value="${value%"${value##*[![:space:]]}"}"

                case "$key" in
                        MEMORY_WARN|SWAP_WARN|DISK_WARN|INODE_WARN)
                                if [[ ! "$value" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                                        printf "Error: Invalid value for %s\n" "$key" >&2
                                        return 1
                                fi
                                if ! awk -v value="$value" 'BEGIN {exit !(value >= 0 && value <= 100)}'; then
                                        printf "Error: Invalid value for %s\n" "$key" >&2
                                        return 1
                                fi
                        ;;
                        LOAD1_WARN)
                                if [[ ! "$value" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                                        printf "Error: Invalid value for LOAD1_WARN\n" >&2
                                        return 1
                                fi
                                ;;
                        *)
                                printf "Error: Unknown configuration key: %s\n" "$key" >&2
                                return 1
                                ;;
                esac

                if [[ -v "config[$key]" ]]; then
                        printf "Error: Duplicate configuration key: %s\n" "$key" >&2
                        return 1
                fi

                config["$key"]="$value"

        done < "$config_file"

        for key in MEMORY_WARN SWAP_WARN DISK_WARN INODE_WARN LOAD1_WARN; do
                if [[ ! -v "config[$key]" ]]; then
                        printf "Error: Missing configuration key: %s\n" "$key" >&2
                        return 1
                fi
        done

        return 0
}

function greater_equal () {
        awk -v value="$1" -v threshold="$2" 'BEGIN { exit !(value >= threshold) }'
}

function collect (){
	
	time_utc=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
	if [ -z "$time_utc" ]; then
    		time_utc="NA"
	fi

	time_epoch=$(date +%s)
	if [ -z "$time_epoch" ]; then
    		time_epoch="NA"
	fi

	hostname=$(hostname)
	if [ -z "$hostname" ]; then
    		hostname="NA"
	fi
	
	os_id=$(cat /etc/os-release | grep ^ID= | cut -f 2 -d "=" | tr -d '"')
	if [ -z "$os_id" ]; then
    		os_id="NA"
	fi
			
	os_ver=$(cat /etc/os-release | grep ^VERSION_ID= | tr -d '"' | cut -f 2 -d "=" | cut -f 1 -d " ")
	if [ -z "$os_ver" ]; then
    		os_ver="NA"
	fi
	
	uptime_seconds=$(cat /proc/uptime | cut -f 1 -d " ")
	if [ -z "$uptime_seconds" ]; then
    		uptime_seconds="NA"
        else
            uptime_seconds=$(printf "%.2f" "$uptime_seconds")
    fi
	
	if [[ -r /proc/loadavg ]] && read -r l1 l5 l15 _ < /proc/loadavg &&
       [[ "$l1" =~ ^[0-9]+([.][0-9]+)?$ && "$l5" =~ ^[0-9]+([.][0-9]+)?$ && "$l15" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        load=("$(LC_ALL=C printf '%.2f' "$l1")" "$(LC_ALL=C printf '%.2f' "$l5")" "$(LC_ALL=C printf '%.2f' "$l15")")
    else
        load=(NA NA NA)
    fi
	load1=${load[0]}
	if [ -z "$load1" ]; then
    		load1="NA"
	fi
	
	load5=${load[1]}
	if [ -z "$load5" ]; then
    		load5="NA"
	fi
	
	load15=${load[2]}
	if [ -z "$load15" ]; then
        	load15="NA"
	fi
	
	memory_total_kib=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
    memory_available_kib=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null)
	if [ -z "$memory_total_kib" ]; then
        	memory_total_kib="NA"
	fi
	if [ -z "$memory_available_kib" ]; then
        	memory_available_kib="NA"
	fi
	if [ "$memory_total_kib" = "NA" ] || [ "$memory_available_kib" = "NA" ] || [ "$memory_total_kib" -eq 0 ]; then
        	memory_used_percent="NA"
	else
        	memory_used_percent=$(awk -v total=$memory_total_kib -v available=$memory_available_kib 'BEGIN { printf "%.2f", 100 * (total - available) / total }')
	fi

	swap_total_kib=$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
	swap_free_kib=$(awk '/^SwapFree:/ {print $2}' /proc/meminfo 2>/dev/null)
	if [ -z "$swap_total_kib" ]; then
        	swap_total_kib="NA"
	fi
	if [ -z "$swap_free_kib" ]; then
        	swap_free_kib="NA"
	fi
	if [ "$swap_total_kib" = "NA" ] || [ "$swap_free_kib" = "NA" ]; then
        	swap_used_percent="NA"

	elif [ "$swap_total_kib" -eq 0 ]; then
        	swap_used_percent="NA"
	else
        	swap_used_percent=$(awk -v total=$swap_total_kib -v free=$swap_free_kib 'BEGIN { printf "%.2f", 100 * (total - free) / total }')
	fi

	read -a root_data <<< $(LC_ALL=C df -Pk / | awk 'NR>1 {print $2, $3, $4, $5}' | tr "%" "\n")
	root_total_kib=${root_data[0]}
	root_used_kib=${root_data[1]}
	root_available_kib=${root_data[2]}
	if [ -z "${root_data[3]}" ]; then
        root_used_percent="NA"
    else
        root_used_percent=$(printf "%.2f" "${root_data[3]}")
    fi
	if [ -z "$root_total_kib" ]; then
        root_total_kib="NA"
	fi
	if [ -z "$root_used_kib" ]; then
        	root_used_kib="NA"
	fi
	if [ -z "$root_available_kib" ]; then
        	root_available_kib="NA"
	fi
	if [ -z "$root_used_percent" ]; then
        	root_used_percent="NA"
	fi

	read -a root_idata <<< $(LC_ALL=C df -Pi / | awk 'NR>1 {print $2, $3, $4, $5}' | tr "%" "\n")
	root_inodes_total=${root_idata[0]}
    root_inodes_used=${root_idata[1]}
    root_inodes_free=${root_idata[2]}
	if [ -z "${root_idata[3]}" ]; then
        root_inodes_used_percent="NA"
    else
        root_inodes_used_percent=$(printf "%.2f" "${root_idata[3]}")
    fi
	if [ -z "$root_inodes_total" ]; then
        root_inodes_total="NA"
	fi
	if [ -z "$root_inodes_used" ]; then
        	root_inodes_used="NA"
	fi
	if [ -z "$root_inodes_free" ]; then
        	root_inodes_free="NA"
	fi
	if [ -z "$root_inodes_used_percent" ]; then
        	root_inodes_used_percent="NA"
	fi
	
	memory_warn=${config[MEMORY_WARN]}
	if [ "$memory_used_percent" = "NA" ]; then
        memory_status="UNKNOWN"
    elif greater_equal "$memory_used_percent" "$memory_warn"; then
            memory_status="WARNING"
    else
            memory_status="OK"
    fi
	
	swap_warn=${config[SWAP_WARN]}
    if [ "$swap_total_kib" = "NA" ]; then
            swap_status="UNKNOWN"
    elif [ "$swap_total_kib" -eq 0 ]; then
            swap_status="NOT_CONFIGURED"
    elif [ "$swap_used_percent" = "NA" ]; then
            swap_status="UNKNOWN"
    elif greater_equal "$swap_used_percent" "$swap_warn"; then
            swap_status="WARNING"
    else
            swap_status="OK"
    fi

	disk_warn=${config["DISK_WARN"]}
    if [ "$root_used_percent" = "NA" ]; then
            disk_status="UNKNOWN"
    elif greater_equal "$root_used_percent" "$disk_warn"; then
            disk_status="WARNING"
    else
            disk_status="OK"
    fi

	inode_warn=${config["INODE_WARN"]}
    if [ "$root_inodes_used_percent" = "NA" ]; then
            inode_status="UNKNOWN"
    elif greater_equal "$root_inodes_used_percent" "$inode_warn"; then
            inode_status="WARNING"
    else
            inode_status="OK"
    fi

	load1_warn=${config["LOAD1_WARN"]}
    if [ "$load1" = "NA" ]; then
            load1_status="UNKNOWN"
    elif greater_equal "$load1" "$load1_warn"; then
            load1_status="WARNING"
    else
            load1_status="OK"
    fi
    
    if [[ "$memory_status" == "WARNING" || "$swap_status" == "WARNING" || "$disk_status" == "WARNING" || "$inode_status" == "WARNING" || "$load1_status" == "WARNING" ]]; then
        overall_status="WARNING"
        elif [[ "$memory_status" == "UNKNOWN" || "$swap_status" == "UNKNOWN" || "$disk_status" == "UNKNOWN" || "$inode_status" == "UNKNOWN" || "$load1_status" == "UNKNOWN" ]]; then
                overall_status="UNKNOWN"
        else
                overall_status="OK"
        fi

    memory_warn_report=$(printf "%.2f" "$memory_warn")
    swap_warn_report=$(printf "%.2f" "$swap_warn")
    disk_warn_report=$(printf "%.2f" "$disk_warn")
    inode_warn_report=$(printf "%.2f" "$inode_warn")
    load1_warn_report=$(printf "%.2f" "$load1_warn")
    if [ "$swap_used_percent" = "NA" ]; then
            swap_report_value="NA"
    else
            swap_report_value="${swap_used_percent}%"
    fi

    printf -v snap_data \
    'key\tvalue
timestamp_utc\t%s
timestamp_epoch\t%s
hostname\t%s
os_id\t%s
os_version\t%s
uptime_seconds\t%s
load1\t%s
load5\t%s
load15\t%s
memory_total_kib\t%s
memory_available_kib\t%s
memory_used_percent\t%s
swap_total_kib\t%s
swap_free_kib\t%s
swap_used_percent\t%s
root_total_kib\t%s
root_used_kib\t%s
root_available_kib\t%s
root_used_percent\t%s
root_inodes_total\t%s
root_inodes_used\t%s
root_inodes_free\t%s
root_inodes_used_percent\t%s
memory_warn\t%s
swap_warn\t%s
disk_warn\t%s
inode_warn\t%s
load1_warn\t%s
memory_status\t%s
swap_status\t%s
disk_status\t%s
inode_status\t%s
load_status\t%s
overall_status\t%s' \
    "$time_utc" \
    "$time_epoch" \
    "$hostname" \
    "$os_id" \
    "$os_ver" \
    "$uptime_seconds" \
    "$load1" \
    "$load5" \
    "$load15" \
    "$memory_total_kib" \
    "$memory_available_kib" \
    "$memory_used_percent" \
    "$swap_total_kib" \
    "$swap_free_kib" \
    "$swap_used_percent" \
    "$root_total_kib" \
    "$root_used_kib" \
    "$root_available_kib" \
    "$root_used_percent" \
    "$root_inodes_total" \
    "$root_inodes_used" \
    "$root_inodes_free" \
    "$root_inodes_used_percent" \
    "$memory_warn" \
    "$swap_warn" \
    "$disk_warn" \
    "$inode_warn" \
    "$load1_warn" \
    "$memory_status" \
    "$swap_status" \
    "$disk_status" \
    "$inode_status" \
    "$load1_status" \
    "$overall_status"

    if [[ "$uptime_seconds" == NA ]]; then
        uptime_int=0
        uptime_formatted="NA"
    else
        uptime_int=$(LC_ALL=C awk -v n="$uptime_seconds" 'BEGIN {printf "%.0f", n}')
    fi
    if [[ "$uptime_seconds" != NA ]]; then
    uptime_formatted=$(printf "%d day%s, %02d:%02d:%02d" \
        "$((uptime_int / 86400))" \
        "$(if [ "$((uptime_int / 86400))" -eq 1 ]; then printf ""; else printf "s"; fi)" \
        "$((uptime_int % 86400 / 3600))" \
        "$((uptime_int % 3600 / 60))" \
        "$((uptime_int % 60))")
    fi
    snapshot_name="snapshot-${time_utc//[-:]/}-$$.tsv"

    printf -v report_data \
    'SYSTEM HEALTH REPORT
Time: %s
Host: %s
OS: %s %s
Uptime: %s
Scope: System information visible to this process

%-20s %-12s %-25s %s
%-20s %-12s %-25s %s
%-20s %-12s %-25s %s
%-20s %-12s %-25s %s
%-20s %-12s %-25s %s
%-20s %-12s %-25s %s

Load averages: %s / %s / %s
Overall status: %s
Snapshot: %s
' \
    "$time_utc" \
    "$hostname" \
    "$os_id" \
    "$os_ver" \
    "$uptime_formatted" \
    "Metric" "Value" "Warning threshold" "Status" \
    "RAM usage" "${memory_used_percent}%" "${memory_warn_report}%" "$memory_status" \
    "Swap usage" "${swap_report_value}" "${swap_warn_report}%" "$swap_status" \
    "Root disk" "${root_used_percent}%" "${disk_warn_report}%" "$disk_status" \
    "Root inodes" "${root_inodes_used_percent}%" "${inode_warn_report}%" "$inode_status" \
    "Load 1 min" "$load1" "$load1_warn_report" "$load1_status" \
    "$load1" "$load5" "$load15" \
    "$overall_status" \
    "$snapshot_name"

    if [ ! -d "$5" ]; then
        if ! mkdir -p -- "$5"; then
                printf "Error: Cannot create output directory: %s\n" "$5" >&2
                return 1
        fi
    fi
    
    snapshot_path="${5}/${snapshot_name}"

    if [ -e "$snapshot_path" ]; then
            printf "Error: Snapshot already exists: %s\n" "$snapshot_path" >&2
            return 1
    fi
    printf '%s' "$snap_data" > "$snapshot_path"
    printf '%s' "$report_data" | tee "${5}/latest-report.txt"

}

function checkLine () {
        key=$2
        value=$3
        if [[ -v "keysFound[$key]" ]]; then
                parse_error="Duplicate key: $key"
                return 1
        fi
        valid=0

        for required in "${validKey[@]}"; do
                if [ "$key" = "$required" ]; then
                        valid=1
                        break
                fi
        done

        if [ "$valid" -eq 0 ]; then
                parse_error="Unknown key: $key"
                return 1
        fi

        case "$key" in
                timestamp_utc)
                        if [[ ! "$value" =~ ^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]Z$ ]]; then
                                parse_error="Invalid timestamp_utc: $value"
                                return 1
                        fi
                ;;
                timestamp_epoch)
                        if [[ ! "$value" =~ ^[0-9]+$ ]]; then
                                parse_error="Invalid timestamp_epoch: $value"
                                return 1
                        fi
                ;;
                memory_total_kib|memory_available_kib|swap_total_kib|swap_free_kib|root_total_kib|root_used_kib|root_available_kib|root_inodes_total|root_inodes_used|root_inodes_free)
                        if [[ ! "$value" =~ ^([0-9]+|NA)$ ]]; then
                                parse_error="Invalid value $value for key $key"
                                return 1
                        fi
                ;;
                hostname|os_id|os_version)
                        if [[ -z "$value" ]]; then
                                parse_error="Empty value $value for key $key"
                                return 1
                        fi
                ;;
                load1|load5|load15|memory_used_percent|swap_used_percent|root_used_percent|root_inodes_used_percent|uptime_seconds)
                        if [[ ! "$value" =~ ^([0-9]+(\.[0-9]+)?|NA)$ ]]; then
                                parse_error="Invalid $key: $value"
                                return 1
                        fi
                ;;
                memory_warn|swap_warn|disk_warn|inode_warn)
                        if [[ ! "$value" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                                parse_error="Invalid threshold $key: $value"
                                return 1
                        fi
                        if ! awk -v value="$value" 'BEGIN {exit !(value >= 0 && value <= 100)}'; then
                                parse_error="Threshold outside 0..100: $key"
                                return 1
                        fi
                ;;
                load1_warn)
                        if [[ ! "$value" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
                                parse_error="Invalid threshold load1_warn: $value"
                                return 1
                        fi
                ;;
                memory_status|disk_status|inode_status|load_status|overall_status)
                        if [[ ! "$value" =~ ^(OK|WARNING|UNKNOWN)$ ]]; then
                                parse_error="Invalid $key: $value"
                                return 1
                        fi
                ;;
                swap_status)
                        if [[ ! "$value" =~ ^(OK|WARNING|UNKNOWN|NOT_CONFIGURED)$ ]]; then
                                parse_error="Invalid value $value for key $key"
                                return 1
                        fi
                ;;
                *)
                        parse_error="Unknown key: $key"
                        return 1
                ;;
        esac     
        keysFound["$key"]=1
        fileValues["$1,$key"]="$value"
        return 0
}

function parseFile () {
        local line key value extra linecounter=0
        validKeysFound=0
        while IFS= read -r line || [[ -n "$line" ]]; do
                if [ -z "$line" ]; then
                        parse_error="Malformed line $((linecounter + 1))"
                        return 1
                fi

                ((linecounter++))

                if [ "$linecounter" -eq 1 ]; then
                        if [ "$line" != $'key\tvalue' ]; then
                                parse_error="Invalid header"
                                return 1
                        fi
                        continue
                fi

                if [[ "$line" != *$'\t'* ]]; then
                        parse_error="Missing tab on line $linecounter"
                        return 1
                fi

                # Must have precisely ONE literal tab, even if an extra column is empty.
                if [[ "${line#*$'\t'}" == *$'\t'* ]]; then
                        parse_error="Malformed line $linecounter"
                        return 1
                fi
                key=${line%%$'\t'*}
                value=${line#*$'\t'}

                if [ -z "$key" ] || [ -z "$value" ]; then
                        parse_error="Malformed line $linecounter"
                        return 1
                fi
                checkLine "$1" "$key" "$value" || return 1
                ((validKeysFound++))

        done < "$1"

        for required in "${validKey[@]}"; do
                if [[ ! -v "keysFound[$required]" ]]; then
                        parse_error="Missing key: $required"
                        return 1
                fi
        done
        return 0
}

function try_initialize_metric () {
        local metric="$1"
        local file="$2"
        local value="${fileValues["$file,$metric"]}"

        local min_var="${metric}_min"
        local max_var="${metric}_max"
        local max_ts_var="${metric}_max_timestamp"

        if [ "$value" = "NA" ]; then
                return
        fi

        if [ -z "${!min_var}" ]; then
                printf -v "$min_var" "%s" "$value"
        fi
        if [ -z "${!max_var}" ]; then
                printf -v "$max_var" "%s" "$value"
                printf -v "$max_ts_var" "%s" "${fileValues["$file,timestamp_utc"]}"
        fi
}

function check_min_max () {
        metric="$1"
        sum_var="${metric}_sum"
        count_var="${metric}_valid_count"
        max_var="${metric}_max"
        min_var="${metric}_min"
        max_timestamp_var="${metric}_max_timestamp"

        value="${fileValues["$2,$1"]}"

        if [ "$value" != "NA" ]; then
                printf -v "$count_var" "%d" "$(( ${!count_var:-0} + 1 ))"

                printf -v "$sum_var" "%s" \
                        "$(awk -v a="${!sum_var:-0}" -v b="$value" \
                        'BEGIN {print a+b}')"

                if [[ $(awk -v a="$value" -v b="${!max_var}" \
                        'BEGIN {if (a>b) print 1; else print 0}') == 1 ]] ||
                   { [[ $(awk -v a="$value" -v b="${!max_var}" 'BEGIN {print (a==b)}') == 1 ]] &&
                     [[ "${fileValues["$2,timestamp_utc"]}" < "${!max_timestamp_var}" ]]; }; then
                        printf -v "$max_var" "%s" "$value"
                        printf -v "$max_timestamp_var" "%s" \
                                "${fileValues["$2,timestamp_utc"]}"
                fi

                if [[ $(awk -v a="$value" -v b="${!min_var}" \
                        'BEGIN {if (a<b) print 1; else print 0}') == 1 ]]; then
                        printf -v "$min_var" "%s" "$value"
                fi
        fi
}

function check_timestamp_min_max () {
        metric="$1"
        max_var="${metric}_max"
        min_var="${metric}_min"
        value="${fileValues["$2,$1"]}"

        if [[ "$value" > "${!max_var}" ]]; then
                printf -v "$max_var" "%s" "$value"
        fi

        if [[ "$value" < "${!min_var}" ]]; then
                printf -v "$min_var" "%s" "$value"
        fi
}

function set_final_metric () {
        metric="$1"

        count_var="${metric}_valid_count"
        min_var="${metric}_min"
        max_var="${metric}_max"
        avg_var="${metric}_avg"
        max_timestamp_var="${metric}_max_timestamp"
        latest_var="${metric}_last_valid_value"

        if [ "${!count_var}" -eq 0 ]; then
                printf -v "$min_var" "%s" "NA"
                printf -v "$max_var" "%s" "NA"
                printf -v "$avg_var" "%s" "NA"
                printf -v "$max_timestamp_var" "%s" "NA"
                printf -v "$latest_var" "%s" "NA"
        fi
}

function check_latest_value () {
        metric="$1"
        file="$2"

        value="${fileValues["$file,$metric"]}"
        timestamp="${fileValues["$file,timestamp_utc"]}"

        if [ "$value" = "NA" ]; then
                return
        fi

        timestamp_var="${metric}_latest_timestamp"
        value_var="${metric}_last_valid_value"

        if [ -z "${!timestamp_var}" ] || [[ "$timestamp" > "${!timestamp_var}" ]]; then

                printf -v "$timestamp_var" "%s" "$timestamp"
                printf -v "$value_var" "%s" "$value"
        fi
}

function check_status () {
        metric="$1"
        warn="${metric}_WARNING_count"
        unknown="${metric}_UNKNOWN_count"
        nc="${metric}_NOT_CONFIGURED_count"
        ok="${metric}_OK_count"

        value="${fileValues["$2,$1"]}"

        if [ "$value" = "WARNING" ]; then
                printf -v "$warn" "%d" "$(( ${!warn:-0} + 1 ))"

        elif [ "$value" = "UNKNOWN" ]; then
                printf -v "$unknown" "%d" "$(( ${!unknown:-0} + 1 ))"

        elif [ "$value" = "NOT_CONFIGURED" ]; then
                printf -v "$nc" "%d" "$(( ${!nc:-0} + 1 ))"

        elif [ "$1" = "overall_status" ] && [ "$value" = "OK" ]; then
                printf -v "$ok" "%d" "$(( ${!ok:-0} + 1 ))"
        fi
}

function check_avg () {
        local metric="$1"
        local sum_var="${metric}_sum"
        local count_var="${metric}_valid_count"

        if [ "${!count_var:-0}" -gt 0 ]; then
                printf -v "${metric}_avg" "%.2f" \
                        "$(awk -v sum="${!sum_var:-0}" \
                               -v count="${!count_var}" \
                               'BEGIN {print sum/count}')"
        else
                printf -v "${metric}_avg" "%s" "NA"
        fi
}

function summarize () {
        fileList=$(find "$3" -maxdepth 1 -type f -name "snapshot-*.tsv" | sort)
        declare -ga validKey=("timestamp_utc" "timestamp_epoch" "hostname" "os_id" "os_version" "uptime_seconds" "load1" "load5" "load15" "memory_total_kib" "memory_available_kib" "memory_used_percent" "swap_total_kib" "swap_free_kib" "swap_used_percent" "root_total_kib" "root_used_kib" "root_available_kib" "root_used_percent" "root_inodes_total" "root_inodes_used" "root_inodes_free" "root_inodes_used_percent" "memory_warn" "swap_warn" "disk_warn" "inode_warn" "load1_warn" "memory_status" "swap_status" "disk_status" "inode_status" "load_status" "overall_status")
        declare -gA keysFound   #to skip dups
        declare -gA skippedFiles  
        skipped=0 
        validFiles=0
        declare -gA fileValues
        declare -g parse_error

        memory_used_percent_valid_count=0
        swap_used_percent_valid_count=0
        root_used_percent_valid_count=0
        root_inodes_used_percent_valid_count=0
        load1_valid_count=0

        memory_used_percent_sum=0
        swap_used_percent_sum=0
        root_used_percent_sum=0
        root_inodes_used_percent_sum=0
        load1_sum=0

        memory_status_WARNING_count=0
        memory_status_UNKNOWN_count=0

        swap_status_WARNING_count=0
        swap_status_UNKNOWN_count=0
        swap_status_NOT_CONFIGURED_count=0

        disk_status_WARNING_count=0
        disk_status_UNKNOWN_count=0

        inode_status_WARNING_count=0
        inode_status_UNKNOWN_count=0

        load_status_WARNING_count=0
        load_status_UNKNOWN_count=0

        overall_status_OK_count=0
        overall_status_WARNING_count=0
        overall_status_UNKNOWN_count=0

        declare -g memory_used_percent_last_valid_value swap_used_percent_last_valid_value root_used_percent_last_valid_value root_inodes_used_percent_last_valid_value load1_last_valid_value
        declare -g memory_used_percent_latest_timestamp swap_used_percent_latest_timestamp root_used_percent_latest_timestamp root_inodes_used_percent_latest_timestamp load1_latest_timestamp

        declare -g memory_used_percent_min swap_used_percent_min root_used_percent_min root_inodes_used_percent_min load1_min
        declare -g memory_used_percent_max swap_used_percent_max root_used_percent_max root_inodes_used_percent_max load1_max
        declare -g memory_used_percent_avg swap_used_percent_avg root_used_percent_avg root_inodes_used_percent_avg load1_avg

        declare -g timestamp_utc_min timestamp_utc_max

        thresholds_initialized=0
        thresholds_changed=0

        while IFS= read -r file; do

                unset keysFound
                declare -gA keysFound


                if [ ! -f "$file" ]; then
                        printf "Error: File not found: %s\n" "$file" >&2
                        continue
                fi
                parseFile "$file"
                if [ "$?" -ne 0 ]; then
                        printf "Skipping invalid snapshot: %s (%s)\n" "$file" "$parse_error" >&2
                        skippedFiles[skipped]=$file
                        ((skipped++))
                        continue
                fi
                ((validFiles++))

                if [ -z "$summary_hostname" ]; then
                        summary_hostname=${fileValues["$file,hostname"]}
                fi

                try_initialize_metric "memory_used_percent" "$file"
                try_initialize_metric "swap_used_percent" "$file"
                try_initialize_metric "root_used_percent" "$file"
                try_initialize_metric "root_inodes_used_percent" "$file"
                try_initialize_metric "load1" "$file"
                if [ -z "$timestamp_utc_min" ]; then
                        timestamp_utc_min=${fileValues["$file,timestamp_utc"]}
                        timestamp_utc_max=${fileValues["$file,timestamp_utc"]}
                fi
                                
                check_min_max "memory_used_percent" "$file"
                check_min_max "swap_used_percent" "$file"
                check_min_max "root_used_percent" "$file" 
                check_min_max "root_inodes_used_percent" "$file"
                check_min_max "load1" "$file"

                check_timestamp_min_max "timestamp_utc" "$file"

                check_status "memory_status" "$file"
                check_status "swap_status" "$file"
                check_status "disk_status" "$file"
                check_status "inode_status" "$file"
                check_status "load_status" "$file"
                check_status "overall_status" "$file"

                check_latest_value "memory_used_percent" "$file"
                check_latest_value "swap_used_percent" "$file"
                check_latest_value "root_used_percent" "$file"
                check_latest_value "root_inodes_used_percent" "$file"
                check_latest_value "load1" "$file"


                if [ "$thresholds_initialized" -eq 0 ]; then
                        first_memory_warn=${fileValues["$file,memory_warn"]}
                        first_swap_warn=${fileValues["$file,swap_warn"]}
                        first_disk_warn=${fileValues["$file,disk_warn"]}
                        first_inode_warn=${fileValues["$file,inode_warn"]}
                        first_load1_warn=${fileValues["$file,load1_warn"]}
                        thresholds_initialized=1
                else
                        if [ "${fileValues["$file,memory_warn"]}" != "$first_memory_warn" ] || \
                        [ "${fileValues["$file,swap_warn"]}" != "$first_swap_warn" ] || \
                        [ "${fileValues["$file,disk_warn"]}" != "$first_disk_warn" ] || \
                        [ "${fileValues["$file,inode_warn"]}" != "$first_inode_warn" ] || \
                        [ "${fileValues["$file,load1_warn"]}" != "$first_load1_warn" ]; then
                                thresholds_changed=1
                        fi
                fi

        done <<< "$fileList"
        if [ "$validFiles" -eq 0 ]; then
                printf "Error: No valid snapshots\n" >&2
                return 1
        fi

        if [ "$thresholds_changed" -eq 0 ]; then
                thresholds_report="Unchanged"
        else
                thresholds_report="Changed"
        fi

        check_avg "memory_used_percent"
        check_avg "swap_used_percent"
        check_avg "root_used_percent"
        check_avg "root_inodes_used_percent"
        check_avg "load1"

        set_final_metric "memory_used_percent"
        set_final_metric "swap_used_percent"
        set_final_metric "root_used_percent"
        set_final_metric "root_inodes_used_percent"
        set_final_metric "load1"

        if [ "$memory_used_percent_last_valid_value" = "NA" ]; then
                memory_latest_report="NA"
        else
                memory_latest_report="${memory_used_percent_last_valid_value}%"
        fi

        if [ "$swap_used_percent_last_valid_value" = "NA" ]; then
                swap_latest_report="NA"
        else
                swap_latest_report="${swap_used_percent_last_valid_value}%"
        fi

        if [ "$root_used_percent_last_valid_value" = "NA" ]; then
                disk_latest_report="NA"
        else
                disk_latest_report="${root_used_percent_last_valid_value}%"
        fi

        if [ "$root_inodes_used_percent_last_valid_value" = "NA" ]; then
                inode_latest_report="NA"
        else
                inode_latest_report="${root_inodes_used_percent_last_valid_value}%"
        fi

        output=$(printf \
"SYSTEM HEALTH SUMMARY

Host: %s
Valid snapshots: %d
Period: %s to %s
Thresholds: %s
%-13s %5s %8s %9s %8s %6s %7s %3s
%-13s %5s %8s %9s %8s %6s %7s %3s
%-13s %5s %8s %9s %8s %6s %7s %3s
%-13s %5s %8s %9s %8s %6s %7s %3s
%-13s %5s %8s %9s %8s %6s %7s %3s
%-13s %5s %8s %9s %8s %6s %7s %3s

Maximum timestamps:
RAM %%: %s
Swap %%: %s
Root disk %%: %s
Inodes %%: %s
Load 1 min: %s

Overall snapshot states: OK=%s WARNING=%s UNKNOWN=%s
Latest valid values: RAM=%s, Swap=%s, Disk=%s, Inodes=%s, Load1=%s
Skipped invalid files: %s" \
"$summary_hostname" \
"$validFiles" \
"$timestamp_utc_min" \
"$timestamp_utc_max" \
"$thresholds_report" \
"Metric" "Valid" "Min" "Average" "Max" "Warn" "Unknown" "N/C" \
"RAM %" "$memory_used_percent_valid_count" "$memory_used_percent_min" "$memory_used_percent_avg" "$memory_used_percent_max" "$memory_status_WARNING_count" "$memory_status_UNKNOWN_count" "0" \
"Swap %" "$swap_used_percent_valid_count" "$swap_used_percent_min" "$swap_used_percent_avg" "$swap_used_percent_max" "$swap_status_WARNING_count" "$swap_status_UNKNOWN_count" "$swap_status_NOT_CONFIGURED_count" \
"Root disk %" "$root_used_percent_valid_count" "$root_used_percent_min" "$root_used_percent_avg" "$root_used_percent_max" "$disk_status_WARNING_count" "$disk_status_UNKNOWN_count" "0" \
"Inodes %" "$root_inodes_used_percent_valid_count" "$root_inodes_used_percent_min" "$root_inodes_used_percent_avg" "$root_inodes_used_percent_max" "$inode_status_WARNING_count" "$inode_status_UNKNOWN_count" "0" \
"Load 1 min" "$load1_valid_count" "$load1_min" "$load1_avg" "$load1_max" "$load_status_WARNING_count" "$load_status_UNKNOWN_count" "0" \
"$memory_used_percent_max_timestamp" \
"$swap_used_percent_max_timestamp" \
"$root_used_percent_max_timestamp" \
"$root_inodes_used_percent_max_timestamp" \
"$load1_max_timestamp" \
"$overall_status_OK_count" \
"$overall_status_WARNING_count" \
"$overall_status_UNKNOWN_count" \
"$memory_latest_report" \
"$swap_latest_report" \
"$disk_latest_report" \
"$inode_latest_report" \
"$load1_last_valid_value" \
"$skipped")

    printf '%s\n' "$output" | tee "$5"
                
}

if [ "$#" -eq 0 ]; then
	echo -e "No Arguments..." >&2
	exit 1
fi

check_parameters "$@" || exit 1
