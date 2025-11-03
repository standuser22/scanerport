#!/bin/bash

# Script de Escaneo de Puertos Automatizado con Detección de Red y Auto-inicio
# Descripción: Escanea la red local y puertos abiertos usando nmap
# Uso: sudo ./scanerport.sh

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # Sin color

# Configuración
LOG_DIR="/var/log/port_scanner"
SCRIPT_PATH="$(readlink -f "$0")"
SERVICE_NAME="port-scanner-boot"
SERVICE_PATH="/etc/systemd/system/${SERVICE_NAME}.service"

# Función para crear el servicio systemd
install_autostart() {
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════════${NC}"
    echo -e "${CYAN}  INSTALACIÓN DE ESCANEO AUTOMÁTICO        ${NC}"
    echo -e "${CYAN}═══════════════════════════════════════════${NC}"
    echo ""
    echo "Esta configuración hará que al iniciar tu PC:"
    echo "  • Se escanee automáticamente la red local"
    echo "  • Se detecten todos los dispositivos conectados"
    echo "  • Se escaneen los puertos de TU computadora"
    echo "  • Se guarden logs en $LOG_DIR"
    echo ""
    read -p "¿Deseas instalar el escaneo automático? (s/n): " confirm
    
    if [ "$confirm" != "s" ]; then
        echo -e "${YELLOW}[INFO]${NC} Instalación cancelada"
        return
    fi
    
    # Crear directorio de logs
    mkdir -p $LOG_DIR
    
    # Crear servicio systemd
    cat > $SERVICE_PATH << EOF
[Unit]
Description=Escaneo automático de puertos y red al inicio
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=$SCRIPT_PATH --auto-scan
StandardOutput=journal
StandardError=journal
RemainAfterExit=no

[Install]
WantedBy=multi-user.target
EOF
    
    # Habilitar servicio
    systemctl daemon-reload
    systemctl enable $SERVICE_NAME.service
    
    echo ""
    echo -e "${GREEN}[✓] Instalación completada exitosamente${NC}"
    echo ""
    echo -e "${CYAN}Información importante:${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "• Los logs se guardarán en: ${YELLOW}$LOG_DIR${NC}"
    echo -e "• Se mantendrán los últimos 10 escaneos"
    echo ""
    echo -e "${CYAN}Comandos útiles:${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "• Ver último log: ${GREEN}cat $LOG_DIR/\$(ls -t $LOG_DIR | head -1)${NC}"
    echo -e "• Probar ahora: ${GREEN}sudo $SCRIPT_PATH --auto-scan${NC}"
    echo -e "• Ver estado: ${GREEN}sudo systemctl status $SERVICE_NAME${NC}"
    echo -e "• Desactivar: ${GREEN}sudo systemctl disable $SERVICE_NAME${NC}"
    echo ""
}

# Función para desinstalar el autostart
uninstall_autostart() {
    echo ""
    echo -e "${YELLOW}Desinstalando escaneo automático...${NC}"
    
    if [ -f "$SERVICE_PATH" ]; then
        systemctl disable $SERVICE_NAME.service 2>/dev/null
        systemctl stop $SERVICE_NAME.service 2>/dev/null
        rm -f $SERVICE_PATH
        systemctl daemon-reload
        echo -e "${GREEN}[✓] Escaneo automático desinstalado${NC}"
    else
        echo -e "${YELLOW}[INFO]${NC} No hay escaneo automático instalado"
    fi
    echo ""
}

# Función de escaneo automático (ejecutado al inicio del sistema)
auto_scan() {
    timestamp=$(date +%Y%m%d_%H%M%S)
    log_file="$LOG_DIR/boot_scan_${timestamp}.log"
    
    # Esperar a que la red esté lista
    sleep 10
    
    # Obtener información de red
    my_ip=$(hostname -I | awk '{print $1}')
    gateway=$(ip route | grep default | awk '{print $3}')
    network=$(ip route | grep -v default | grep -E '^[0-9]' | awk '{print $1}' | head -1)
    
    {
        echo "═══════════════════════════════════════════════════════"
        echo "    ESCANEO AUTOMÁTICO AL INICIO DEL SISTEMA"
        echo "    Fecha: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "═══════════════════════════════════════════════════════"
        echo ""
        echo "[INFO] IP Local: $my_ip"
        echo "[INFO] Gateway: $gateway"
        echo "[INFO] Red: $network"
        echo ""
        
        # Escanear dispositivos en la red
        echo "[SCAN] Escaneando dispositivos en la red..."
        echo ""
        echo "┌──────────────────────────────────────────────────────┐"
        echo "│  IP Address          │  Hostname                     │"
        echo "├──────────────────────────────────────────────────────┤"
        
        nmap -sn $network -oG - | grep "Up" | while read -r line; do
            ip=$(echo $line | awk '{print $2}')
            hostname=$(echo $line | grep -oP '\(\K[^)]+' || echo "---")
            
            if [ "$ip" = "$my_ip" ]; then
                printf "│  %-18s │  %-28s │\n" "$ip" "$hostname (TU PC)"
            elif [ "$ip" = "$gateway" ]; then
                printf "│  %-18s │  %-28s │\n" "$ip" "$hostname (Router)"
            else
                printf "│  %-18s │  %-28s │\n" "$ip" "$hostname"
            fi
        done
        
        echo "└──────────────────────────────────────────────────────┘"
        echo ""
        
        # Escanear puertos de la computadora local
        echo "[SCAN] Escaneando puertos abiertos en tu PC ($my_ip)..."
        echo ""
        echo "═══════════════════════════════════════════════════════"
        echo "    PUERTOS ABIERTOS EN TU COMPUTADORA"
        echo "═══════════════════════════════════════════════════════"
        echo ""
        
        nmap -F --open $my_ip
        
        echo ""
        echo "═══════════════════════════════════════════════════════"
        echo "[INFO] Escaneo completado"
        echo "[INFO] Log guardado en: $log_file"
        echo "═══════════════════════════════════════════════════════"
        
    } | tee $log_file
    
    # Mantener solo los últimos 10 logs
    cd $LOG_DIR 2>/dev/null
    ls -t boot_scan_*.log 2>/dev/null | tail -n +11 | xargs -r rm
    
    exit 0
}

# Verificar argumentos de línea de comandos
if [ "$1" = "--auto-scan" ]; then
    mkdir -p $LOG_DIR
    auto_scan
    exit 0
elif [ "$1" = "--install" ]; then
    if [ "$EUID" -ne 0 ]; then 
        echo -e "${RED}[ERROR]${NC} Debes ejecutar con sudo"
        exit 1
    fi
    install_autostart
    exit 0
elif [ "$1" = "--uninstall" ]; then
    if [ "$EUID" -ne 0 ]; then 
        echo -e "${RED}[ERROR]${NC} Debes ejecutar con sudo"
        exit 1
    fi
    uninstall_autostart
    exit 0
elif [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
    echo "Uso: sudo $0 [OPCIÓN]"
    echo ""
    echo "Opciones:"
    echo "  (sin opción)    Modo interactivo normal"
    echo "  --auto-scan     Ejecutar escaneo automático"
    echo "  --install       Instalar escaneo automático al inicio"
    echo "  --uninstall     Desinstalar escaneo automático"
    echo "  --help, -h      Mostrar esta ayuda"
    echo ""
    exit 0
fi

# Banner
clear
echo "═══════════════════════════════════════════════════════"
echo "    ESCÁNER DE PUERTOS Y RED AUTOMATIZADO"
echo "═══════════════════════════════════════════════════════"
echo ""

# Verificar si se ejecuta como root
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}[ERROR]${NC} Este script debe ejecutarse como root (sudo)"
    exit 1
fi

# Verificar e instalar herramientas necesarias
check_and_install_tools() {
    local tools_to_install=()
    
    if ! command -v nmap &> /dev/null; then
        echo -e "${YELLOW}[INFO]${NC} nmap no está instalado"
        tools_to_install+=("nmap")
    fi
    
    if [ ${#tools_to_install[@]} -gt 0 ]; then
        echo -e "${BLUE}[INFO]${NC} Instalando herramientas necesarias..."
        echo -e "${CYAN}[TOOLS]${NC} ${tools_to_install[*]}"
        
        # Intentar actualizar repositorios (puede fallar, pero continuar)
        echo -e "${YELLOW}[INFO]${NC} Actualizando repositorios..."
        apt-get update 2>/dev/null || echo -e "${YELLOW}[WARN]${NC} No se pudieron actualizar algunos repositorios"
        
        # Instalar herramientas una por una para mayor robustez
        for tool in "${tools_to_install[@]}"; do
            echo -e "${BLUE}[INSTALL]${NC} Instalando $tool..."
            if apt-get install -y "$tool" 2>/dev/null; then
                echo -e "${GREEN}[✓]${NC} $tool instalado correctamente"
            else
                echo -e "${RED}[ERROR]${NC} No se pudo instalar $tool"
                echo -e "${YELLOW}[INFO]${NC} Puedes instalarlo manualmente: sudo apt-get install $tool"
            fi
        done
        
        echo -e "${GREEN}[✓]${NC} Proceso de instalación completado"
        echo ""
    fi
}

check_and_install_tools

# Función para validar IP
validate_ip() {
    local ip=$1
    if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        return 0
    else
        return 1
    fi
}

# ESCANEO AUTOMÁTICO DE RED LOCAL
echo -e "${CYAN}╔════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║     DETECCIÓN DE RED LOCAL                 ║${NC}"
echo -e "${CYAN}╚════════════════════════════════════════════╝${NC}"
echo ""

# Obtener información de red
gateway=$(ip route | grep default | awk '{print $3}')
network=$(ip route | grep -v default | grep -E '^[0-9]' | awk '{print $1}' | head -1)
my_ip=$(hostname -I | awk '{print $1}')

echo -e "${BLUE}[INFO]${NC} Tu IP: ${GREEN}$my_ip${NC}"
echo -e "${BLUE}[INFO]${NC} Gateway: ${GREEN}$gateway${NC}"
echo -e "${BLUE}[INFO]${NC} Red: ${GREEN}$network${NC}"
echo ""

# Escanear hosts activos en la red
echo -e "${YELLOW}[SCAN]${NC} Escaneando dispositivos en la red..."
echo -e "${YELLOW}[SCAN]${NC} Esto puede tomar unos segundos..."
echo ""

# Crear archivo temporal para almacenar resultados
temp_file="/tmp/network_scan_$$.txt"
nmap -sn $network -oG - | grep "Up" > $temp_file

# Contar dispositivos
total_hosts=$(cat $temp_file | wc -l)

echo -e "${GREEN}[RESULTADO]${NC} Se encontraron ${PURPLE}$total_hosts${NC} dispositivos conectados:"
echo ""
echo -e "${CYAN}┌──────────────────────────────────────────────────────┐${NC}"
echo -e "${CYAN}│  IP Address          │  Hostname                     │${NC}"
echo -e "${CYAN}├──────────────────────────────────────────────────────┤${NC}"

# Mostrar dispositivos encontrados
counter=1
while read -r line; do
    ip=$(echo $line | awk '{print $2}')
    hostname=$(echo $line | grep -oP '\(\K[^)]+' || echo "---")
    
    if [ "$ip" = "$my_ip" ]; then
        printf "${CYAN}│${NC}  ${GREEN}%-18s${NC} │  ${GREEN}%-28s${NC} │\n" "$ip" "$hostname (TU PC)"
    elif [ "$ip" = "$gateway" ]; then
        printf "${CYAN}│${NC}  ${YELLOW}%-18s${NC} │  ${YELLOW}%-28s${NC} │\n" "$ip" "$hostname (Router)"
    else
        printf "${CYAN}│${NC}  %-18s │  %-28s │\n" "$ip" "$hostname"
    fi
    counter=$((counter+1))
done < $temp_file

echo -e "${CYAN}└──────────────────────────────────────────────────────┘${NC}"
echo ""

# Guardar lista de IPs en array
mapfile -t network_ips < <(cat $temp_file | awk '{print $2}')

# Limpiar archivo temporal
rm -f $temp_file

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════════${NC}"

# Verificar si el autostart está instalado
echo ""
if [ -f "$SERVICE_PATH" ]; then
    status=$(systemctl is-enabled $SERVICE_NAME.service 2>/dev/null)
    if [ "$status" = "enabled" ]; then
        echo -e "${GREEN}[✓] Escaneo automático al inicio: ACTIVADO${NC}"
    else
        echo -e "${YELLOW}[!] Escaneo automático al inicio: DESACTIVADO${NC}"
    fi
else
    echo -e "${YELLOW}[!] Escaneo automático al inicio: NO INSTALADO${NC}"
fi

# Preguntar si quiere escanear algún dispositivo específico
echo ""
read -p "¿Deseas realizar alguna acción? (s/n): " action

if [ "$action" != "s" ]; then
    echo -e "${GREEN}[INFO]${NC} Saliendo..."
    exit 0
fi

# Menú principal
echo ""
echo -e "${YELLOW}═══════════════════════════════════════════${NC}"
echo -e "${YELLOW}Selecciona una opción:${NC}"
echo -e "${YELLOW}═══════════════════════════════════════════${NC}"
echo "1) Escaneo rápido (puertos comunes)"
echo "2) Escaneo completo (todos los puertos)"
echo "3) Escaneo de servicios y versiones"
echo "4) Escaneo sigiloso (SYN scan)"
echo "5) Escaneo con detección de OS"
echo "6) Escanear todos los dispositivos de la red"
echo "7) Escaneo personalizado"
echo "8) Instalar/Gestionar escaneo automático al inicio"
echo ""
echo "0) Salir"
echo ""
read -p "Opción: " option

case $option in
    0)
        echo -e "${GREEN}[INFO]${NC} Saliendo..."
        exit 0
        ;;
    6)
        # Escaneo de toda la red
        read -p "¿Confirmas escanear puertos de TODOS los dispositivos? (s/n): " confirm_all
        if [ "$confirm_all" = "s" ]; then
            echo -e "${YELLOW}[SCAN]${NC} Escaneando puertos de toda la red..."
            OUTPUT_DIR="scan_results"
            mkdir -p $OUTPUT_DIR
            timestamp=$(date +%Y%m%d_%H%M%S)
            nmap -p- --open $network -oN "$OUTPUT_DIR/network_full_scan_${timestamp}.txt"
            echo -e "${GREEN}[DONE]${NC} Escaneo completado y guardado en $OUTPUT_DIR"
        fi
        exit 0
        ;;
    8)
        # Gestión de autostart
        echo ""
        echo -e "${CYAN}Gestión de Escaneo Automático${NC}"
        echo "1) Instalar escaneo automático al inicio"
        echo "2) Desinstalar escaneo automático"
        echo "3) Probar escaneo automático ahora"
        echo "4) Ver último log de escaneo automático"
        echo "0) Volver"
        echo ""
        read -p "Opción: " autostart_option
        
        case $autostart_option in
            1)
                install_autostart
                ;;
            2)
                uninstall_autostart
                ;;
            3)
                echo -e "${YELLOW}[INFO]${NC} Ejecutando escaneo automático..."
                mkdir -p $LOG_DIR
                $SCRIPT_PATH --auto-scan
                ;;
            4)
                if [ -d "$LOG_DIR" ]; then
                    latest_log=$(ls -t $LOG_DIR/boot_scan_*.log 2>/dev/null | head -1)
                    if [ -n "$latest_log" ]; then
                        echo ""
                        cat "$latest_log"
                    else
                        echo -e "${YELLOW}[INFO]${NC} No hay logs disponibles"
                    fi
                else
                    echo -e "${YELLOW}[INFO]${NC} No hay logs disponibles"
                fi
                ;;
            *)
                echo -e "${YELLOW}[INFO]${NC} Volviendo..."
                ;;
        esac
        exit 0
        ;;
    *)
        # Para opciones 1-5 y 7, solicitar IP
        echo ""
        echo -e "${CYAN}Dispositivos disponibles:${NC}"
        for i in "${!network_ips[@]}"; do
            echo "$((i+1))) ${network_ips[$i]}"
        done
        echo ""
        read -p "Selecciona número o ingresa IP manualmente: " target_input

        # Verificar si es un número (selección de lista) o una IP
        if [[ $target_input =~ ^[0-9]+$ ]] && [ $target_input -le ${#network_ips[@]} ] && [ $target_input -gt 0 ]; then
            target=${network_ips[$((target_input-1))]}
            echo -e "${GREEN}[INFO]${NC} Objetivo seleccionado: $target"
        else
            target=$target_input
            if ! validate_ip $target; then
                echo -e "${RED}[ERROR]${NC} IP inválida"
                exit 1
            fi
        fi

        # Verificar si el host está activo
        echo -e "${BLUE}[INFO]${NC} Verificando si el host está activo..."
        if ! ping -c 1 -W 2 $target &> /dev/null; then
            echo -e "${YELLOW}[WARN]${NC} El host no responde a ping, continuando de todas formas..."
        else
            echo -e "${GREEN}[OK]${NC} Host activo"
        fi
        ;;
esac

# Crear directorio para resultados si no existe
OUTPUT_DIR="scan_results"
mkdir -p $OUTPUT_DIR
timestamp=$(date +%Y%m%d_%H%M%S)
output_file="$OUTPUT_DIR/scan_${target}_${timestamp}.txt"

echo ""
echo -e "${YELLOW}[SCAN]${NC} Iniciando escaneo en $target..."
echo ""

case $option in
    1)
        echo -e "${BLUE}[INFO]${NC} Escaneo rápido de puertos comunes..."
        nmap -F --open $target | tee $output_file
        ;;
    2)
        echo -e "${BLUE}[INFO]${NC} Escaneo completo (puede tardar varios minutos)..."
        nmap -p- --open $target | tee $output_file
        ;;
    3)
        echo -e "${BLUE}[INFO]${NC} Detectando servicios y versiones..."
        nmap -sV --open $target | tee $output_file
        ;;
    4)
        echo -e "${BLUE}[INFO]${NC} Escaneo sigiloso SYN..."
        nmap -sS --open $target | tee $output_file
        ;;
    5)
        echo -e "${BLUE}[INFO]${NC} Detectando sistema operativo..."
        nmap -O --open $target | tee $output_file
        ;;
    7)
        echo -e "${CYAN}Opciones personalizadas:${NC}"
        read -p "Rango de puertos (ej: 1-1000): " port_range
        read -p "Opciones adicionales de nmap (ej: -sV -A): " extra_opts

        echo -e "${BLUE}[INFO]${NC} Escaneo personalizado..."
        nmap -p $port_range $extra_opts --open $target | tee $output_file
        ;;
    *)
        echo -e "${RED}[ERROR]${NC} Opción inválida"
        exit 1
        ;;
esac

echo ""
echo -e "${GREEN}[DONE]${NC} Escaneo completado"
echo -e "${GREEN}[INFO]${NC} Resultados guardados en: $output_file"

# Resumen de puertos abiertos
open_ports=$(grep -E "^[0-9]+/tcp.*open" $output_file | wc -l)
echo -e "${PURPLE}[SUMMARY]${NC} Total de puertos abiertos encontrados: $open_ports"

# Preguntar si quiere ver detalles
read -p "¿Mostrar puertos abiertos con servicios? (s/n): " show_details
if [ "$show_details" = "s" ]; then
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}      PUERTOS ABIERTOS DETECTADOS      ${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    grep -E "^[0-9]+/tcp.*open" $output_file
fi

# Preguntar si quiere exportar a CSV
read -p "¿Exportar resultados a CSV? (s/n): " export_csv
if [ "$export_csv" = "s" ]; then
    csv_file="$OUTPUT_DIR/scan_${target}_${timestamp}.csv"
    echo "Puerto,Estado,Servicio" > $csv_file
    grep -E "^[0-9]+/tcp.*open" $output_file | awk '{print $1","$2","$3}' >> $csv_file
    echo -e "${GREEN}[INFO]${NC} CSV exportado a: $csv_file"
fi

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}           Script finalizado exitosamente              ${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
