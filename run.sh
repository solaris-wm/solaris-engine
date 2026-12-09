set -e

# Defaults
BASE_DATA_DIR="output"
NUM_BATCHES=2
START_BATCH=0
NUM_FLAT_WORLD=1
NUM_NORMAL_WORLD=1
NUM_EPISODES=2
NUM_PLAYERS=2
DATASET_NAME="multiplayer"
FILTER_WATER_EPISODES=true
PLAYERS=(alpha bravo charlie delta echo foxtrot golf hotel india juliett kilo lima mike november oscar papa quebec romeo sierra tango uniform victor whiskey xray yankee zulu)
# Disable Advancements tracking and popups via spigot.yml
DISABLE_ADVANCEMENTS=true
ENCODER="auto" # auto, libx264, or h264_nvenc — used for camera recording and postprocess
POSTPROCESS_WORKERS=8
SMOKE_TEST=0
RECORD_VOXELS=0
EPISODE_TYPES="all"

# Parse CLI args
while [[ $# -gt 0 ]]; do
  case $1 in
    --output-dir)
      BASE_DATA_DIR="$2"
      shift 2
      ;;
    --num-batches)
      NUM_BATCHES="$2"
      shift 2
      ;;
    --start-batch)
      START_BATCH="$2"
      shift 2
      ;;
    --num-flat-world)
      NUM_FLAT_WORLD="$2"
      shift 2
      ;;
    --num-normal-world)
      NUM_NORMAL_WORLD="$2"
      shift 2
      ;;
    --num-episodes)
      NUM_EPISODES="$2"
      shift 2
      ;;
    --num-players)
      NUM_PLAYERS="$2"
      shift 2
      ;;
    --dataset-name)
      DATASET_NAME="$2"
      shift 2
      ;;
    --filter-water-episodes)
      FILTER_WATER_EPISODES="$2"
      shift 2
      ;;
    --disable-advancements)
      DISABLE_ADVANCEMENTS="$2"
      shift 2
      ;;
    --encoder)
      ENCODER="$2"
      shift 2
      ;;
    --postprocess-workers)
      POSTPROCESS_WORKERS="$2"
      shift 2
      ;;
    --smoke-test)
      SMOKE_TEST="$2"
      shift 2
      ;;
    --record-voxels)
      RECORD_VOXELS="$2"
      shift 2
      ;;
    --episode-types)
      EPISODE_TYPES="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo "  --output-dir DIR       Base data directory (default: output)"
      echo "  --num-batches N        Number of batches (default: 2)"
      echo "  --start-batch N        Batch index to start from (default: 0). Use to split batches across machines without collisions."
      echo "  --num-flat-world N     Number of flat worlds per batch (default: 1)"
      echo "  --num-normal-world N   Number of normal worlds per batch (default: 1)"
      echo "  --num-episodes N       Number of episodes (default: 2)"
      echo "  --num-players N        Players per instance (default: 2)"
      echo "  --dataset-name NAME    Dataset name (default: multiplayer)"
      echo "  --filter-water-episodes true|false  Filter water episodes (default: true)"
      echo "  --disable-advancements true|false   Disable advancement pop-ups via spigot.yml (default: true). When true, the controller bootstrap wait is overridden to 0 since popups cannot appear."
      echo "  --encoder ENCODER      Video encoder for camera recording and postprocess: auto, libx264, or h264_nvenc (default: auto). auto probes NVENC in the camera container and falls back to libx264, and postprocess reuses each recording's encoder and quality; libx264/h264_nvenc force both stages."
      echo "  --postprocess-workers N  Parallel postprocess workers (default: 8, max 8 for h264_nvenc)"
      echo "  --smoke-test 0|1       Run one episode per eligible type, alphabetical (default: 0). --num-episodes is ignored in smoke mode."
      echo "  --record-voxels 0|1    Record an agent-centred voxel grid per episode (default: 0)"
      echo "  --episode-types LIST   Comma-separated episode types to run, or 'all' (default: all)"
      echo "  -h, --help             Show this help"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Use --help for usage"
      exit 1
      ;;
  esac
done

BOTS=("${PLAYERS[@]:0:$NUM_PLAYERS}")
BOTS=("${BOTS[@]^}")

TOTAL_INSTANCES=$((NUM_FLAT_WORLD + NUM_NORMAL_WORLD))
MAX_INSTANCES=$((8 / NUM_PLAYERS))
if [[ $TOTAL_INSTANCES -gt $MAX_INSTANCES ]]; then
  echo "Error: total instances ($TOTAL_INSTANCES) exceeds the NVENC limit of 8 simultaneous encoding sessions per GPU." >&2
  echo "  NUM_FLAT_WORLD=$NUM_FLAT_WORLD + NUM_NORMAL_WORLD=$NUM_NORMAL_WORLD = $TOTAL_INSTANCES" >&2
  echo "  With NUM_PLAYERS=$NUM_PLAYERS, please reduce the number of total instances to $MAX_INSTANCES or fewer." >&2
  exit 1
fi

if [[ "$ENCODER" == "h264_nvenc" ]] && [[ "$POSTPROCESS_WORKERS" -gt 8 ]]; then
  echo "Warning: h264_nvenc supports at most 8 concurrent sessions; capping --postprocess-workers from $POSTPROCESS_WORKERS to 8" >&2
  POSTPROCESS_WORKERS=8
fi

# With --encoder auto, no encoder flags are passed: the camera container probes
# NVENC and falls back to libx264, and postprocess (orchestrate.py --encoder auto)
# reuses each recording's encoder and quality.
ENCODER_ARGS=()
POSTPROCESS_ENCODER_ARGS=()
if [[ "$ENCODER" != "auto" ]]; then
  ENCODER_ARGS=(--camera_encoder "$ENCODER")
  POSTPROCESS_ENCODER_ARGS=(--encoder "$ENCODER")
fi

BASE_DATA_COLLECTION_DIR=$BASE_DATA_DIR/data_collection/train
for ((i=START_BATCH; i<START_BATCH+NUM_BATCHES; i++)); do
    BATCH_NAME="batch_$i"
    BATCH_DIR="$BASE_DATA_COLLECTION_DIR/$BATCH_NAME"
    COMPOSE_DIR="$BATCH_DIR/compose_configs"

    CAMERA_OUTPUT_BASES=()
    CAMERA_DATA_BASES=()
    for ((p=0; p<NUM_PLAYERS; p++)); do
        CAMERA_OUTPUT_BASES+=("$BATCH_DIR/camera/output_${PLAYERS[p]}")
        CAMERA_DATA_BASES+=("$BATCH_DIR/camera/data_${PLAYERS[p]}")
    done

    python3 generate_compose.py \
        --compose_dir "$COMPOSE_DIR" \
        --base_port 25590 \
        --base_rcon_port 25600 \
        --act_recorder_port 8110 \
        --coord_port 8120 \
        --data_dir "$BATCH_DIR/data" \
        --output_dir "$BATCH_DIR/output" \
        --num_players $NUM_PLAYERS \
        --camera_output_bases "${CAMERA_OUTPUT_BASES[@]}" \
        --camera_data_bases "${CAMERA_DATA_BASES[@]}" \
        --smoke_test $SMOKE_TEST \
        --num_flatland_world $NUM_FLAT_WORLD \
        --num_normal_world $NUM_NORMAL_WORLD \
        --num_episodes $NUM_EPISODES \
        --eval_time_set_day 0 \
        --record_voxels $RECORD_VOXELS \
        --episode_types "$EPISODE_TYPES" \
        --viewer_rendering_disabled 1 \
        --gpu_mode egl \
        --disable_advancements "$DISABLE_ADVANCEMENTS" \
        "${ENCODER_ARGS[@]}"

    python3 orchestrate.py start --build --compose-dir "$COMPOSE_DIR" --logs-dir "$BATCH_DIR/logs" --num-players $NUM_PLAYERS
    python3 orchestrate.py status --compose-dir "$COMPOSE_DIR" --logs-dir "$BATCH_DIR/logs" --num-players $NUM_PLAYERS
    python3 orchestrate.py logs --compose-dir "$COMPOSE_DIR" --tail 20 --logs-dir "$BATCH_DIR/logs" --num-players $NUM_PLAYERS
    python3 orchestrate.py stop --compose-dir "$COMPOSE_DIR" --num-players $NUM_PLAYERS
    # Fix Docker root-owned file permissions so re-runs and postprocessing work
    docker run --rm -v "$(pwd)/$BATCH_DIR:/workspace" alpine chown -R "$(id -u):$(id -g)" /workspace
    python3 orchestrate.py postprocess --compose-dir "$COMPOSE_DIR" --workers "$POSTPROCESS_WORKERS" "${POSTPROCESS_ENCODER_ARGS[@]}" --output-dir "$BATCH_DIR/aligned" --num-players $NUM_PLAYERS
done

if [[ "$FILTER_WATER_EPISODES" == "true" ]]; then
  echo "Detecting water episodes"
  python3 postprocess/detect_water_episodes_batch.py --base-path $BASE_DATA_COLLECTION_DIR --num-workers 8 --out-path $BASE_DATA_COLLECTION_DIR/water_episodes.json
fi

echo "Preparing train dataset"
python3 postprocess/prepare_train_dataset.py --source-dir $BASE_DATA_COLLECTION_DIR --destination-dir $BASE_DATA_DIR/datasets/$DATASET_NAME --bots "${BOTS[@]}"

if [[ "$FILTER_WATER_EPISODES" == "true" ]]; then
  echo "Filtering train dataset"
  python3 postprocess/filter_dataset.py --episodes-json $BASE_DATA_COLLECTION_DIR/water_episodes.json $BASE_DATA_DIR/datasets/$DATASET_NAME
fi

echo "Splitting train dataset"
python3 postprocess/split_train_test.py $BASE_DATA_DIR/datasets/$DATASET_NAME

echo "Annotating some of the test split videos"
python3 postprocess/annotate_video_batch.py $BASE_DATA_DIR/datasets/$DATASET_NAME
