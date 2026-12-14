# Change log

Change log file for tracking changes for myself.

The format is based on [Keep a Changelog](http://keepachangelog.com/en/1.0.0/)

## [Unreleased]

### Added

- Added smooth voxel parallax, will apply when `Voxel Parallax` and `Smooth Parallax` are both enabled;
  - Will provide analytic hit result with smooth look, does **NOT** work well on high resolution textures;

### Changed

- Enabled `Texture > Parallax > Voxel Parallax` by default;
- Sun rendering in smooth reflection will consider shadow sample now;
- Improved blindness/darkness with other fogs;

## [1.3.0] - 2026-12-09

### Added

- Added support for 26.4 icicle and ice crystal;
- Added `Reflection > Screen space reflection edge fade`, disabled by default;

### Changed

- Greatly smoothed horizons near sea level;
- Updated atmosphere scattering function, provide even better result with less sample around sea level;
  - Space look on sunset/sunrise might be a bit worse. You can restore previous atmosphere view sample count in shader options.
- Marked 1.7.10 as compatible through only Angelica, Optifine 1.7.10 is not supported;
- Jittered light level on translucent terrain to make smoother look on light level based effect;
- Improved subsurface scattering fading on shadow mapping range;
- Slightly improved screen space shadow with TAA;
- Reordered and merged some shaders to slightly improve performance;
- Adjusted how refraction offset scale with depth;
- Improved screen space reflection quality with SuperResolution;
- Do translucent stuff before reflection to let them show in reflection;
- Disabled screen sky check in reflection when camera is not in air;
- `Experimental > Underground mode` also disables end flash now;
- Changed fog color in powder snow;

### Fixed

- Fixed wrong direction used when consider if reflection direction hits sky in screen pixels;
- Fixed taa offset scale in some effects when SuperResolution is enabled;
- Fixed wrong reflection hit length when SuperResolution is enabled;
- Fixed screen space reflection may self hit when ray start point near objects closer to camera;
- Fixed atmosphere fog when low sky light area place hits sky in reflection;
- Fixed rain bloom fog still applies when player camera is not in air;
- Fixed unstable screen space reflection hit length when ray starts too close to camera;
- Fixed held directional light level calculation affect terrain block light level;
- Fixed water fog being bright after enable `Experimental > Underground mode` or in the end;
- Fixed solid reflection won't occluded by cloud;
- Fixed screen space shadow on held items that using subsurface scattering;

## [1.2.0] - 2026-09-26

### Added

- Added end flash effect on supported Iris versions;
- Added `Texture > Normal > Entity vertex TBN` option, can provide smooth normal look on some mod entities;
- Added TAA_HISTORY_WEIGHT and TAA_HISTORY_CLIP_VARIANCE option;
- Added water fog scattering options;
- Added GT7 tonemapping;
- Added `Texture > Normal > Directional light level` option, provide better lighting with texture normal, but may look strange in certain scene;
- Added `Texture > Parallax > Smooth parallax offset` option, make smooth parallax matches pixel range, also affect `Parallax based normal`;
- Added physics ocean v3 compat;
- Added Distant Horizons' LoD texture support (require Distant Horizons 3.2.1 or above, and Iris 1.11.4 or above);
- Added support for enchantment glint in Iris 26.3;
- Added colorwheel indirect shadow cull support (require Colorwheel 1.3.0 or above);

### Changed

- Adjusted default water look;
- Improved rain fog rendering on sky and far away terrain when camera in cave;
- Reduced rain fog strength when player is too high in atmosphere;
- Removed beacon's alpha cutout in block entities shaders on 1.17+ and 1.15-, should provide better mod translucent block entities support;
- Jittered cloud shadow light sampling;
- No longer apply light leaking fix on sky in reflection rendering if ray direction in screen hits sky pixel;

### Fixed

- Fixed particle rendering in 1.12.2 (and maybe 1.8.9);
- Fixed top and bottom face normal of item models using `builtin/generated` in 1.12.2 (and maybe 1.8.9);
- Fixed objects with strange `mc_midTexCoord` may break translucent check in shadow;
- Fixed bloom become darker on screen edge;

## [1.1.0] - 2026-08-10

### Added

- Added SuperResolution mod compat;
- Added 26.2 new blocks to needed hardcoded support list;
- Added 26.3 (up to 26.3 snapshot 3) new blocks to needed hardcoded support list;
- Added physics ocean v2 compat (require Physics Mod Pro v185c or later versions);
- Added normal clamping to physics ocean wave (already exist on common/DH/Voxy water);
- Added PARALLAX_DOF support for DoF focus point (previously it does not run on focus point depth);

### Changed

- Reworked water wave on default WATER_TYPE, and added some customize options for it;
- Normalized colorwheel light level;
- Adjusted sky lighting strength to fit some option change during rain;
- HARDCODED_EMISSIVE now only applies on blocks;
- Using sky light level of start block instead of camera in light leaking fix for reflection;
- Updated sky light fading curve;
- Using rendered sun but not specular in smooth reflection;
- Adjusted sunlight shadow outside shadowmapping;
- Adjusted rainy volumetric light/fog lighting;
- Adjusted water/powder snow fog during rain;
- Try to avoid allocating main/alt shadowcolor1 to reduce VRAM usage;
- Remapped gbuffer data storage to improve performance on certain effects;

### Fixed

- Fixed anisotropic filter issue on terrain far away caused by interpolation on `coordRange`;
- Fixed self hit on solid reflection near screen edge;
- Fixed color interpolation in refraction (#14);
- Fixed voxy water when setting WATER_TYPE to 1 (Vanilla);
- Fixed sunlight color will contribute to sky lighting on translucent particles in the end;
- Fixed realistic cloud will ignore hit result of last step;
- Fixed DoF when DOF_FOCUS_TEXTURE is not depthtex2, CORRECT_DOF_HAND_DEPTH is on, and focusing on held object;
- Fixed translucent shadow does not consider vertex color;
- Fixed rain puddle on cauldron water may become weaker when setting RAIN_PUDDLE to high below 26.1;

## [1.0.0] - 2026-06-02

### Added

- First release.
