# -*- coding: utf-8 -*-
"""
X-Monkey & TOBOT: автоматическая подготовка проекта.

Unreal сам запускает этот файл при каждом открытии редактора (нужен плагин Python
Editor Script Plugin, он включён в XMonkeyTobot.uproject).

Что делает (только то, чего ещё нет, поэтому второй запуск занимает секунду):
  1. Создаёт материалы игры в /Game/XMT/Materials.
  2. Импортирует 3D-модели из папки репозитория assets/models в /Game/XMT/Models
     (роботы и обезьяны со скелетом и движениями, машины, корабли).
  3. Импортирует музыку и звуки из assets/music и assets/sfx в /Game/XMT/Audio.

Если нужно переимпортировать всё заново: закройте Unreal, удалите папку
Content/XMT и откройте проект снова.
"""

import json
import os
import unreal

SETUP_VERSION = 3

PROJECT_DIR = os.path.normpath(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
REPO_ASSETS = os.path.normpath(os.path.join(PROJECT_DIR, "..", "..", "assets"))
MARKER = os.path.join(PROJECT_DIR, "Saved", "xmt_setup_v%d.done" % SETUP_VERSION)
REPORT = os.path.join(PROJECT_DIR, "Saved", "XMT_report.txt")
MODEL_STATE = os.path.join(PROJECT_DIR, "Saved", "xmt_model_versions.json")

# Версии моделей. Когда файл .glb в репозитории меняется, поднимаем здесь его номер:
# редактор удалит старую копию и импортирует модель заново. Остальные не трогаются.
# Версия музыки: когда треки в assets/music меняются, поднимаем номер — папка музыки
# в проекте удаляется и импортируется заново.
MUSIC_VERSION = 3

MODEL_VERSIONS = {
    # v2: колёса отделены от корпуса (wheel_FL/FR/RL/RR), чтобы крутиться
    "cars/mini": 2, "cars/tractor": 2, "cars/suv": 2, "cars/sport": 2,
    "cars/lambo": 2, "cars/cross": 2, "cars/firetruck": 2, "cars/ioniq": 2,
    # v2: подол плаща S не тянется за ногами и в руку
    "robots/cowgirl": 3,
    # v2: ноги X заново привязаны к костям бедра, голени и стопы
    "robots/x_armor": 3,
    # v2: шерсть под мышкой ходит с рукой, внутри тела закрыты дыры
    "monkeys/orangutan": 3,
    # v2/v3: 16 новых движений (серии ударов, летящий пинок, сальто, стрельба, танец, царапанье)
    # и красный кузов минивэна Z
    "monkeys/chimp": 2, "monkeys/lava_monster": 2, "monkeys/macaque": 2,
    "monkeys/muscular": 2, "monkeys/simio": 2, "monkeys/trooper": 2,
    "robots/a_sleek": 2, "robots/b_tank": 2, "robots/centurion": 2,
    "robots/d_light": 2, "robots/h_winged": 2, "robots/medic": 2,
    "robots/patrol": 2, "robots/pi_warrior": 2, "robots/r_train": 2,
    "robots/t_heavy": 2, "robots/twin": 2, "robots/z_bulky": 2,
    "x12_mech": 2, "x12_mech_noshield": 2, "cars/minivan": 2,
}

# Какие модели нужны игре. Пути — относительно assets/models (без .glb).
MODELS = [
    # роботы-тоботы
    "robots/t_heavy", "robots/x_armor", "robots/d_light", "robots/z_bulky",
    "robots/pi_warrior", "robots/h_winged", "robots/patrol", "robots/medic",
    "robots/b_tank", "robots/r_train", "robots/cowgirl", "robots/a_sleek",
    "robots/twin", "robots/centurion", "x12_mech", "x12_mech_noshield",
    # обезьяны
    "monkeys/chimp", "monkeys/simio", "monkeys/trooper", "monkeys/macaque",
    "monkeys/orangutan", "monkeys/muscular", "monkeys/lava_monster",
    # машины тоботов
    "cars/tractor", "cars/suv", "cars/mini", "cars/sport", "cars/minivan",
    "cars/lambo", "cars/cross", "cars/heli", "cars/moped", "cars/firetruck",
    "cars/tank", "cars/train", "cars/griffon", "cars/ioniq", "cars/plane",
    # космос и эффекты
    "space/ship", "space/saucer", "space/flagship",
    "giant/giant_mech", "city/kaiju", "vehicles/rover",
    # бластеры тоботов
    "blasters/t", "blasters/x", "blasters/d", "blasters/y", "blasters/z", "blasters/pi", "blasters/w", "blasters/h",
    "blasters/p", "blasters/l", "blasters/b", "blasters/e", "blasters/s", "blasters/a", "blasters/tw",
]


def log(msg):
    unreal.log("[XMT setup] " + msg)


def asset_tools():
    return unreal.AssetToolsHelpers.get_asset_tools()


def folder_has_assets(path):
    try:
        return len(unreal.EditorAssetLibrary.list_assets(path, recursive=True)) > 0
    except Exception:
        return False


def import_files(files, dest):
    tasks = []
    for f in files:
        t = unreal.AssetImportTask()
        t.set_editor_property("filename", f)
        t.set_editor_property("destination_path", dest)
        t.set_editor_property("automated", True)
        t.set_editor_property("save", True)
        t.set_editor_property("replace_existing", True)
        tasks.append(t)
    if tasks:
        asset_tools().import_asset_tasks(tasks)
    return tasks


# ---------------------------------------------------------------- материалы

def _param_vector(mat, name, value, x, y):
    mel = unreal.MaterialEditingLibrary
    n = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, x, y)
    n.set_editor_property("parameter_name", name)
    n.set_editor_property("default_value", value)
    return n


def _param_scalar(mat, name, value, x, y):
    mel = unreal.MaterialEditingLibrary
    n = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, x, y)
    n.set_editor_property("parameter_name", name)
    n.set_editor_property("default_value", value)
    return n


def _new_material(name):
    path = "/Game/XMT/Materials/" + name
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        return None
    return asset_tools().create_asset(name, "/Game/XMT/Materials", unreal.Material, unreal.MaterialFactoryNew())


def _usage(mat):
    for prop in ("used_with_skeletal_mesh", "used_with_instanced_static_meshes", "used_with_niagara_sprites",
                 "used_with_niagara_meshes", "used_with_static_lighting"):
        try:
            mat.set_editor_property(prop, True)
        except Exception:
            pass


def make_materials():
    mel = unreal.MaterialEditingLibrary

    # Основной PBR-материал: цвет, металл, шероховатость, свечение.
    m = _new_material("M_XMT_Surface")
    if m:
        c = _param_vector(m, "BaseColor", unreal.LinearColor(0.5, 0.5, 0.5, 1.0), -600, -200)
        mt = _param_scalar(m, "Metallic", 0.0, -600, 0)
        r = _param_scalar(m, "Roughness", 0.5, -600, 100)
        e = _param_vector(m, "Emissive", unreal.LinearColor(0, 0, 0, 1), -600, 250)
        mel.connect_material_property(c, "", unreal.MaterialProperty.MP_BASE_COLOR)
        mel.connect_material_property(mt, "", unreal.MaterialProperty.MP_METALLIC)
        mel.connect_material_property(r, "", unreal.MaterialProperty.MP_ROUGHNESS)
        mel.connect_material_property(e, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
        _usage(m)
        mel.recompile_material(m)
        unreal.EditorAssetLibrary.save_asset("/Game/XMT/Materials/M_XMT_Surface")
        log("создан M_XMT_Surface")

    # Светящийся материал для эффектов: без освещения, складывается со сценой.
    g = _new_material("M_XMT_Glow")
    if g:
        g.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
        g.set_editor_property("blend_mode", unreal.BlendMode.BLEND_ADDITIVE)
        g.set_editor_property("two_sided", True)
        c = _param_vector(g, "Color", unreal.LinearColor(1, 1, 1, 1), -600, 0)
        k = _param_scalar(g, "Intensity", 5.0, -600, 200)
        mul = mel.create_material_expression(g, unreal.MaterialExpressionMultiply, -300, 100)
        mel.connect_material_expressions(c, "", mul, "A")
        mel.connect_material_expressions(k, "", mul, "B")
        mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
        _usage(g)
        mel.recompile_material(g)
        unreal.EditorAssetLibrary.save_asset("/Game/XMT/Materials/M_XMT_Glow")
        log("создан M_XMT_Glow")

    # Полупрозрачный материал: стекло, энергетические щиты, предупреждающие круги.
    t = _new_material("M_XMT_Translucent")
    if t:
        t.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
        t.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
        t.set_editor_property("two_sided", True)
        c = _param_vector(t, "Color", unreal.LinearColor(1, 0.1, 0.05, 1), -600, 0)
        k = _param_scalar(t, "Intensity", 3.0, -600, 200)
        o = _param_scalar(t, "Opacity", 0.5, -600, 300)
        mul = mel.create_material_expression(t, unreal.MaterialExpressionMultiply, -300, 100)
        mel.connect_material_expressions(c, "", mul, "A")
        mel.connect_material_expressions(k, "", mul, "B")
        mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
        mel.connect_material_property(o, "", unreal.MaterialProperty.MP_OPACITY)
        _usage(t)
        mel.recompile_material(t)
        unreal.EditorAssetLibrary.save_asset("/Game/XMT/Materials/M_XMT_Translucent")
        log("создан M_XMT_Translucent")


# ---------------------------------------------------------------- модели и звук

def _load_model_state():
    try:
        with open(MODEL_STATE, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def _save_model_state(state):
    try:
        os.makedirs(os.path.dirname(MODEL_STATE), exist_ok=True)
        with open(MODEL_STATE, "w", encoding="utf-8") as f:
            json.dump(state, f, ensure_ascii=False, indent=1)
    except Exception:
        pass


def models_outdated():
    state = _load_model_state()
    return (any(state.get(rel, 1) < v for rel, v in MODEL_VERSIONS.items())
            or state.get("_music", 1) < MUSIC_VERSION
            or models_missing())


def models_missing():
    # новая модель в assets/models (например, blasters/t), которой ещё нет в проекте
    base = os.path.join(REPO_ASSETS, "models")
    for rel in MODELS:
        src = os.path.join(base, rel.replace("/", os.sep) + ".glb")
        if os.path.isfile(src) and not folder_has_assets("/Game/XMT/Models/" + rel):
            return True
    return False


def import_models(task):
    base = os.path.join(REPO_ASSETS, "models")
    state = _load_model_state()
    for rel in MODELS:
        task.enter_progress_frame(1, "Импорт модели: " + rel)
        src = os.path.join(base, rel.replace("/", os.sep) + ".glb")
        dest = "/Game/XMT/Models/" + rel
        if not os.path.isfile(src):
            log("нет файла " + src)
            continue
        want = MODEL_VERSIONS.get(rel, 1)
        if folder_has_assets(dest):
            if state.get(rel, 1) >= want:
                continue
            # модель обновилась: старую копию убираем целиком, иначе останутся лишние детали
            log("обновление " + rel + " до версии %d" % want)
            try:
                unreal.EditorAssetLibrary.delete_directory(dest)
            except Exception as e:
                unreal.log_warning("[XMT setup] не удалось удалить %s: %s" % (dest, e))
                continue
        log("импорт " + rel)
        import_files([src], dest)
        state[rel] = want
        _save_model_state(state)


def import_audio(task):
    state = _load_model_state()
    if state.get("_music", 1) < MUSIC_VERSION:
        log("обновление музыки до версии %d" % MUSIC_VERSION)
        try:
            if unreal.EditorAssetLibrary.does_directory_exist("/Game/XMT/Audio/Music"):
                unreal.EditorAssetLibrary.delete_directory("/Game/XMT/Audio/Music")
        except Exception as e:
            unreal.log_warning("[XMT setup] не удалось удалить старую музыку: %s" % e)
        state["_music"] = MUSIC_VERSION
        _save_model_state(state)
    for sub, dest, loop in (("music", "/Game/XMT/Audio/Music", True), ("sfx", "/Game/XMT/Audio/Sfx", False)):
        task.enter_progress_frame(1, "Импорт звука: " + sub)
        folder = os.path.join(REPO_ASSETS, sub)
        if not os.path.isdir(folder):
            continue
        files = []
        for name in sorted(os.listdir(folder)):
            stem, ext = os.path.splitext(name)
            if ext.lower() not in (".wav", ".ogg", ".flac", ".mp3"):
                continue
            if unreal.EditorAssetLibrary.does_asset_exist(dest + "/" + stem):
                continue
            files.append(os.path.join(folder, name))
        if files:
            log("импорт %d файлов из %s" % (len(files), sub))
        for f in files:
            # по одному файлу: если какой-то не прочитается, остальные всё равно импортируются
            try:
                import_files([f], dest)
            except Exception as e:
                unreal.log_warning("[XMT setup] не импортирован %s: %s" % (f, e))
            stem = os.path.splitext(os.path.basename(f))[0]
            if not unreal.EditorAssetLibrary.does_asset_exist(dest + "/" + stem):
                unreal.log_warning("[XMT setup] после импорта нет звука " + stem)
        if loop:
            for path in unreal.EditorAssetLibrary.list_assets(dest, recursive=False):
                try:
                    snd = unreal.EditorAssetLibrary.load_asset(path)
                    if isinstance(snd, unreal.SoundWave) and not snd.get_editor_property("looping"):
                        snd.set_editor_property("looping", True)
                        unreal.EditorAssetLibrary.save_loaded_asset(snd)
                except Exception as e:
                    unreal.log_warning("[XMT setup] не включён повтор для %s: %s" % (path, e))



# ---------------------------------------------------------------- отчёт

def _class_name(path):
    try:
        data = unreal.EditorAssetLibrary.find_asset_data(path)
        return str(data.asset_class_path.asset_name)
    except Exception:
        return "?"


def write_report():
    """Записывает в Saved/XMT_report.txt, что реально оказалось в проекте после импорта."""
    lines = []
    for rel in ("robots/t_heavy", "monkeys/chimp", "monkeys/orangutan", "monkeys/muscular"):
        dest = "/Game/XMT/Models/" + rel
        kinds = {}
        anims = []
        for path in unreal.EditorAssetLibrary.list_assets(dest, recursive=True):
            c = _class_name(path)
            kinds[c] = kinds.get(c, 0) + 1
            if c == "AnimSequence":
                anims.append(path.split("/")[-1].split(".")[0])
        lines.append("%s: %s" % (rel, ", ".join("%s=%d" % kv for kv in sorted(kinds.items())) or "ПУСТО"))
        lines.append("   движения: " + (", ".join(sorted(anims)[:20]) or "НЕТ"))
    for dest in ("/Game/XMT/Audio/Music", "/Game/XMT/Audio/Sfx"):
        items = unreal.EditorAssetLibrary.list_assets(dest, recursive=True)
        names = [p.split("/")[-1].split(".")[0] for p in items]
        lines.append("%s: %d (%s)" % (dest, len(items), ", ".join(names[:8])))
    text = "\n".join(lines)
    for l in lines:
        log(l)
    try:
        os.makedirs(os.path.dirname(REPORT), exist_ok=True)
        with open(REPORT, "w", encoding="utf-8") as f:
            f.write(text + "\n")
    except Exception:
        pass


def run_setup():
    if not os.path.isdir(REPO_ASSETS):
        unreal.log_warning("[XMT setup] Не найдена папка " + REPO_ASSETS +
                           ". Проект Unreal должен лежать внутри репозитория (папка Unreal/XMonkeyTobot).")
        return
    total = len(MODELS) + 3
    with unreal.ScopedSlowTask(total, "X-Monkey & TOBOT: первая подготовка проекта (несколько минут)") as task:
        task.make_dialog(True)
        task.enter_progress_frame(1, "Материалы")
        make_materials()
        import_models(task)
        import_audio(task)
    try:
        os.makedirs(os.path.dirname(MARKER), exist_ok=True)
        with open(MARKER, "w") as f:
            f.write("ok")
    except Exception:
        pass
    log("готово")


_handle = None


def _in_editor():
    # В режиме игры (Играть.bat, -game) функции редактора недоступны, настройка там не нужна
    try:
        args = unreal.SystemLibrary.get_command_line().lower().split()
    except Exception:
        args = []
    return "-game" not in args and hasattr(unreal, "EditorAssetLibrary")


def _need_setup_now():
    try:
        return not os.path.isfile(MARKER) or models_outdated() or not unreal.EditorAssetLibrary.does_asset_exist("/Game/XMT/Materials/M_XMT_Surface")
    except Exception:
        return False


def _tick(_dt):
    global _handle
    reg = unreal.AssetRegistryHelpers.get_asset_registry()
    if reg.is_loading_assets():
        return
    unreal.unregister_slate_post_tick_callback(_handle)
    if _need_setup_now():
        try:
            run_setup()
        except Exception as e:
            unreal.log_error("[XMT setup] ошибка: %s" % e)
    try:
        write_report()
    except Exception as e:
        unreal.log_warning("[XMT setup] отчёт не записан: %s" % e)


if _in_editor():
    _handle = unreal.register_slate_post_tick_callback(_tick)
