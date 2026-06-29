#!/usr/bin/env bash

set -e

FILES=()
TEXTS=()
OUTPUT="brain_flash_output.mp4"
RES="1080" # Default vertical resolution if flag isn't provided

usage() {
    echo "Usage: $0 -i <file1> [-t \"text1\"] -i <file2> [-t \"text2\"] ... [-r <any_height>] [-o output.mp4]"
    echo ""
    echo "Example with weird resolution:"
    echo "  $0 -r 666 -t \"HAUNTED SYSTEM FLASH...\" -i Disk1.img -o spooky_dos.mp4"
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -i) [[ -n "$2" && "$2" != -* ]] && FILES+=("$2") && shift 2 || usage ;;
        -t) [[ -n "$2" && "$2" != -* ]] && TEXTS[${#FILES[@]}]="$2" && shift 2 || usage ;;
        -r) [[ -n "$2" && "$2" != -* ]] && RES="$2" && shift 2 || usage ;;
        -o) [[ -n "$2" && "$2" != -* ]] && OUTPUT="$2" && shift 2 || usage ;;
        *) usage ;;
    esac
done

if [ ${#FILES[@]} -eq 0 ]; then usage; fi

# ---------------------------------------------------------
# Dynamic 4:3 Aspect Ratio & Font Scaling Calculations
# ---------------------------------------------------------
H=$RES
# Calculate 4:3 width: (Height * 4 / 3)
W=$(( H * 4 / 3 ))

# Video codecs require even dimensions. Force width and height to be even numbers.
if [ $((W % 2)) -ne 0 ]; then W=$((W + 1)); fi
if [ $((H % 2)) -ne 0 ]; then H=$((H + 1)); fi

# Dynamically scale text elements relative to the height
# Base scaling anchor matches the old 1080p profile rules smoothly
PTS=$(( H * 48 / 1080 ))
SP=$(( H * 16 / 1080 ))

# Prevent font size from shrinking to zero on extremely low custom numbers
if [ $PTS -lt 3 ]; then PTS=3; fi
if [ $SP -lt 1 ]; then SP=1; fi

echo "=== Dynamic Profile Applied ==="
echo "Target Resolution Canvas: ${W}x${H} (Visually centered square data grid)"
echo "Auto Font Sizing Matrix: Point Size ${PTS} / Interline Spacing ${SP}"
echo "---------------------------------------------------------"

TMP_DIR=$(mktemp -d -t brain_flash_XXXXXX)
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

CONCAT_FILE="$TMP_DIR/join.txt"
touch "$CONCAT_FILE"

for i in "${!FILES[@]}"; do
    FILE="${FILES[$i]}"
    TEXT="${TEXTS[$i]}"
    
    if [ ! -f "$FILE" ]; then
        echo "Error: Input file '$FILE' not found!" >&2
        exit 1
    fi

    echo "=== Processing Item $((i+1)): $FILE ==="

    if [ -n "$TEXT" ]; then
        echo "Generating custom ${H}p text slide..."
        IMG_PATH="$TMP_DIR/text_$i.png"
        TXT_VID_PATH="$TMP_DIR/chunk_text_$i.mp4"
        FORMATTED_TEXT=$(echo -e "$TEXT")
        
        # Uses dynamically computed variables for the ImageMagick call
        magick -size ${W}x${H} xc:black -gravity center -fill white \
            -pointsize $PTS -interline-spacing $SP -annotate 0 "$FORMATTED_TEXT" "$IMG_PATH"
            
        ffmpeg -y -loglevel error -loop 1 -i "$IMG_PATH" -f lavfi -i "sine=frequency=60:duration=4" \
            -c:v libx264 -crf 18 -pix_fmt yuv420p -r 43.0666 -c:a aac -b:a 128k -shortest "$TXT_VID_PATH"
            
        echo "file '$TXT_VID_PATH'" >> "$CONCAT_FILE"
    fi

    echo "Encoding data matrix mapped onto scaled ${H}p canvas layout..."
    DATA_VID_PATH="$TMP_DIR/chunk_data_$i.mp4"
    
    # Calculates clean padding offsets based on whatever numbers you passed to the flag
    ffmpeg -y -loglevel error -f rawvideo -pixel_format rgb8 -video_size 32x32 -framerate 43.0666 -i "$FILE" \
        -f u8 -ar 44100 -ac 1 -i "$FILE" \
        -vf "scale=${H}:${H}:flags=neighbor,pad=${W}:${H}:(ow-iw)/2:(oh-ih)/2" \
        -c:v libx264 -crf 18 -pix_fmt yuv420p -r 43.0666 -c:a aac -b:a 128k "$DATA_VID_PATH"
        
    echo "file '$DATA_VID_PATH'" >> "$CONCAT_FILE"
done

echo "=== Assembling custom timeline array losslessly ==="
ffmpeg -y -f concat -safe 0 -i "$CONCAT_FILE" -c copy "$OUTPUT"

echo "Success! Custom dynamic brain flash saved to: $OUTPUT"
