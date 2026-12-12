vec3 rainRippleNormal(vec3 position) {
    float offsetY = mod(floor(frameTimeCounter * 90.0 * RIPPLE_SPEED), 60.0);
    vec2 uv = fract(position.xz / RIPPLE_SCALE);
    uv.y -= offsetY + 59.0;
    uv.y *= 1.0 / 60.0;
    vec3 normal = textureLod(gaux2, uv, 0.0).xyz * 2.0 - 1.0;
    normal.xy *= rainStrength;
    normal.z /= RIPPLE_STRENGTH;
    return normal;
}

vec2 clampCoordRange(vec2 coord, vec4 coordRange) {
    return coordRange.xy + fract(coord) * coordRange.zw;
}

vec3 anisotropicOffsetLod(vec2 albedoTexSize, vec2 albedoTexelSize, vec2 texGradX, vec2 texGradY, vec2 quadSize) {
    //https://www.shadertoy.com/view/4lXfzn
    mat2 qd = inverse(mat2(texGradX * albedoTexSize, texGradY * albedoTexSize));
    qd = transpose(qd) * qd;

    float d = determinant(qd);
    float t = (qd[0][0] + qd[1][1]) * 0.5;

    float D = abs(t * t - d);
    D = D * inversesqrt(D);
    float V = t - D;
    float v = t + D;
    float l = max(0.0, -0.5 * log2(v));

    vec2 A = vec2(qd[0][1], V - qd[0][0]);
    A *= inversesqrt(V * dot(A, A)) / ANISOTROPIC_FILTERING_QUALITY;
    A = signMul(max(vec2(0.0), abs(A)), A) * albedoTexelSize * quadSize;
    return vec3(A, l);
}

vec4 anisotropicFilter(vec2 coord, vec2 offset, float lod, vec4 coordRange, vec2 quadSize) {
    #if ANISOTROPIC_FILTERING_QUALITY > 1
        vec2 sampleCoord = (coord - coordRange.xy) * quadSize + (0.5 - 0.5 * ANISOTROPIC_FILTERING_QUALITY) * offset;
        vec4 albedo = vec4(0.0);
        float opaque = 0.0;
        for (int i = 0; i < ANISOTROPIC_FILTERING_QUALITY; i++) {
            sampleCoord += offset;
            vec4 albedoSample = textureLod(gtexture, clampCoordRange(sampleCoord, coordRange), lod);
            albedo.rgb += albedoSample.rgb * albedoSample.a;
            albedo.a += albedoSample.a;
            opaque = max(opaque, albedoSample.a);
        }
        albedo.rgb *= max(1.0 / albedo.a, 1e-5);
        albedo.a /= ANISOTROPIC_FILTERING_QUALITY;
        albedo.a = clamp(albedo.a + float(opaque > 0.999), 0.0, 1.0) * clamp(texture(gtexture, coord).a * 10.0, 0.0, 1.0);
    #else
        vec2 noise = blueNoiseTemporal(gl_FragCoord.st * texelSize).xy - 0.5;
        vec2 sampleCoord = clampCoordRange((coord - coordRange.xy) * quadSize + noise.x * offset, coordRange);
        vec4 albedo = textureLod(gtexture, sampleCoord, lod);
    #endif

    return albedo;
}

mat3 calcTbnMatrix(vec2 dCoordDX, vec2 dCoordDY, vec3 position, out vec2 textureScale) {
    vec3 dPosDX = dFdx(position);
    vec3 dPosDY = dFdy(position);

    vec3 normal = cross(dPosDX, dPosDY);

    vec3 tangentHelper = dPosDY * dCoordDX.x - dPosDX * dCoordDY.x;
    vec3 tangent = cross(tangentHelper, normal);

    vec3 bitangentHelper = dPosDY * dCoordDX.y - dPosDX * dCoordDY.y;
    vec3 bitangent = cross(bitangentHelper, normal);

    float tangentLen = dot(tangent, tangent);
    tangentLen = inversesqrt(tangentLen + float(tangentLen == 0.0));
    float bitangentLen = dot(bitangent, bitangent);
    bitangentLen = inversesqrt(bitangentLen + float(bitangentLen == 0.0));

    textureScale = vec2(tangentLen * dot(tangentHelper, tangentHelper), bitangentLen * dot(bitangentHelper, bitangentHelper));

    return mat3(tangent * tangentLen, bitangent * bitangentLen, normalize(normal));
}

#ifdef MC_NORMAL_MAP
    #if SMOOTH_PARALLAX_OFFSET == 0
        const vec2 smoothParallaxOffset = vec2(0.0);
    #elif SMOOTH_PARALLAX_OFFSET == 1
        const vec2 smoothParallaxOffset = vec2(-1.0, -1.0);
    #elif SMOOTH_PARALLAX_OFFSET == 2
        const vec2 smoothParallaxOffset = vec2(-1.0,  1.0);
    #elif SMOOTH_PARALLAX_OFFSET == 3
        const vec2 smoothParallaxOffset = vec2( 1.0, -1.0);
    #elif SMOOTH_PARALLAX_OFFSET == 4
        const vec2 smoothParallaxOffset = vec2( 1.0,  1.0);
    #endif

    vec4 heightGather(sampler2D normalSampler, vec2 coord, vec2 coord00, vec4 coordRange, vec2 quadTexelSize, vec2 normalTexSize) {
        ivec2 texel00 = ivec2(coord00);
        ivec2 texel11 = ivec2(clampCoordRange(coord + quadTexelSize, coordRange) * normalTexSize);
        vec4 sh = vec4(
            texelFetch(normalSampler, ivec2(texel00.x, texel11.y), 0).a,
            texelFetch(normalSampler, texel11, 0).a,
            texelFetch(normalSampler, ivec2(texel11.x, texel00.y), 0).a,
            texelFetch(normalSampler, texel00, 0).a
        );
        sh += clamp(1.0 - sh * 1e+10, vec4(0.0), vec4(1.0));
        return sh;
    }

    vec4 heightGather(sampler2D normalSampler, ivec2 texel, ivec2 tileSize, ivec2 maxTexel) {
        ivec2 texel00 = texel;
        ivec2 texel11 = texel + ivec2(1);
        texel11 -= ivec2(greaterThanEqual(texel11, maxTexel)) * tileSize;
        vec4 sh = vec4(
            texelFetch(normalSampler, ivec2(texel00.x, texel11.y), 0).a,
            texelFetch(normalSampler, texel11, 0).a,
            texelFetch(normalSampler, ivec2(texel11.x, texel00.y), 0).a,
            texelFetch(normalSampler, texel00, 0).a
        );
        sh += clamp(1.0 - sh * 1e+10, vec4(0.0), vec4(1.0));
        return sh;
    }

    float bilinearHeightSample(sampler2D normalSampler, vec2 coord, vec4 coordRange, vec2 quadTexelSize, vec2 normalTexSize) {
        vec2 coord00 = clampCoordRange(coord - quadTexelSize, coordRange) * normalTexSize;
        vec4 sh = heightGather(normalSampler, coord, coord00, coordRange, quadTexelSize, normalTexSize);
        vec2 fpc = fract(coord00);
        vec2 x = mix(sh.wx, sh.zy, vec2(fpc.x));
        return mix(x.x, x.y, fpc.y);
    }

    vec3 heightBasedNormal(sampler2D normalSampler, vec2 coord, vec4 coordRange, vec2 quadTexelSize, vec2 normalTexSize, vec2 pixelScale) {
        #ifdef SMOOTH_PARALLAX
            coord += smoothParallaxOffset * 0.5 / normalTexSize;
        #endif
        vec2 tileCoord = (coord - coordRange.xy) / coordRange.zw;
        vec2 coord00 = clampCoordRange(tileCoord - 0.499 * quadTexelSize, coordRange) * normalTexSize;
        vec4 sh = heightGather(normalSampler, tileCoord, coord00, coordRange, 0.499 * quadTexelSize, normalTexSize);

        vec2 fpc = fract(coord00);
        sh.y = sh.x + sh.z - sh.w - sh.y;
        vec3 normal = vec3(
            sh.y * fpc.yx + (sh.w - sh.zx),
            (5.0 / PARALLAX_DEPTH)
        );
        normal.xy *= pixelScale;

        return normal;
    }

    vec4 bilinearNormalSample(sampler2D normalSampler, vec2 coord, vec4 coordRange, vec2 quadTexelSize, vec2 normalTexSize) {
        vec4[4] sh;
        vec2 tileCoord = (coord - coordRange.xy) / coordRange.zw;
        vec2 coord00 = clampCoordRange(tileCoord - 0.5 * quadTexelSize, coordRange);
        vec2 coord11 = clampCoordRange(tileCoord + 0.5 * quadTexelSize, coordRange);
        sh = vec4[4](
            textureLod(normalSampler, vec2(coord00.x, coord11.y), 0.0),
            textureLod(normalSampler, coord11, 0.0),
            textureLod(normalSampler, vec2(coord11.x, coord00.y), 0.0),
            textureLod(normalSampler, coord00, 0.0)
        );
        vec2 fpc = fract(coord * normalTexSize + 0.5);
        return mix(
            mix(sh[3], sh[2], vec4(fpc.x)),
            mix(sh[0], sh[1], vec4(fpc.x)),
            vec4(fpc.y)
        );
    }

    vec2 voxelParallax(
        vec2 coord, vec3 viewPos, mat3 tbnMatrix, vec2 textureScale, vec2 albedoTexSize, vec2 albedoTexelSize, vec4 coordRange,
        inout vec3 parallaxTexNormal, inout float parallaxOffset
    ) {
        vec2 parallaxCoord = coord;
        parallaxOffset = 0.0;
        float sampleHeight = textureLod(normals, coord, 0.0).a;
        sampleHeight += clamp(1.0 - sampleHeight * 1e+10, 0.0, 1.0);

        if (sampleHeight < 0.999) {
            vec3 stepDir = viewPos * tbnMatrix;
            stepDir.xy *= textureScale;
            stepDir.xy *= PARALLAX_DEPTH * albedoTexSize * 0.2;
            stepDir = normalize(stepDir);
            stepDir.z = -stepDir.z;

            coord *= albedoTexSize;
            ivec2 basicTexel = ivec2(round(coordRange.xy * albedoTexSize));
            ivec2 sampleTexel = ivec2(floor(coord));
            vec2 stepLength = abs(1.0 / stepDir.xy);
            ivec2 dirSigned = (floatBitsToInt(stepDir.xy) >> 31) * 2 + 1;
            vec2 nextLength = (dirSigned * (0.5 - coord + sampleTexel) + 0.5) * stepLength;
            ivec2 tileSize = ivec2(round(coordRange.zw * albedoTexSize));
            sampleHeight = 1.0 - sampleHeight;
            sampleTexel -= basicTexel;

            for (int i = 0; i < PARALLAX_QUALITY; i++) {
                float rayLength = min(nextLength.x, nextLength.y);
                float rayHeight = rayLength * stepDir.z;
                if (rayHeight > sampleHeight) {
                    parallaxOffset = sampleHeight;
                    break;
                }
                ivec2 nextPixel = (floatBitsToInt(vec2(rayLength) - nextLength) >> 31) + 1;
                nextLength += nextPixel * stepLength;
                sampleTexel += nextPixel * dirSigned;
                sampleTexel -= ivec2(greaterThanEqual(uvec2(sampleTexel), uvec2(tileSize))) * tileSize * dirSigned;
                sampleHeight = texelFetch(normals, sampleTexel + basicTexel, 0).a;
                sampleHeight += clamp(1.0 - sampleHeight * 1e+10, 0.0, 1.0);
                sampleHeight = 1.0 - sampleHeight;
                if (rayHeight > sampleHeight) {
                    parallaxOffset = rayHeight;
                    parallaxTexNormal = vec3(-nextPixel * dirSigned, 0.0);
                    break;
                }
            }
            parallaxCoord = (sampleTexel + basicTexel + vec2(0.5)) * albedoTexelSize;
        }
        return parallaxCoord;
    }

    vec2 voxelSmoothParallax(
        vec2 coord, vec3 viewPos, mat3 tbnMatrix, vec2 textureScale, vec2 albedoTexSize, vec2 albedoTexelSize, vec4 coordRange, vec2 quadSize,
        inout float parallaxOffset
    ) {
        vec2 parallaxCoord = coord;
        parallaxOffset = 0.0;
        coord = coord * albedoTexSize + smoothParallaxOffset * 0.5 - 0.5;

        ivec2 basicTexel = ivec2(round(coordRange.xy * albedoTexSize));
        ivec2 tileSize = ivec2(round(coordRange.zw * albedoTexSize));
        ivec2 maxTexel = basicTexel + tileSize;
        ivec2 sampleTexel = ivec2(floor(coord));
        sampleTexel += ivec2(lessThan(sampleTexel, basicTexel)) * tileSize;
        vec4 heights = heightGather(normals, sampleTexel, tileSize, maxTexel);
        sampleTexel -= basicTexel;

        if (any(lessThan(heights, vec4(1.0)))) {
            vec3 stepDir = viewPos * tbnMatrix;
            stepDir.xy *= textureScale;
            stepDir.xy *= PARALLAX_DEPTH * albedoTexSize * 0.2;
            stepDir = normalize(stepDir);

            vec2 origin = coord - floor(coord);
            vec2 stepLength = abs(1.0 / stepDir.xy);
            ivec2 dirSigned = (floatBitsToInt(stepDir.xy) >> 31) * 2 + 1;
            vec2 nextLength = (dirSigned * (0.5 - origin) + 0.5) * stepLength;
            float minLength = 0.0;
            float eps = 0.00001 / textureScale.x;

            for (int i = 0; i < PARALLAX_QUALITY; i++) {
                // origin = vec3(a, b, c);
                // direction = vec3(d, e, f)
                //                w  z  x  y
                // heights = vec4(g, h, i, j);

                // mix(mix(g, h, x), mix(i, j, x), y)
                // mix(g + (h - g) * x, i + (j - i) * x, y)

                // g + (h - g) * x + (i - g + (j - i - h + g) * x) * y = z
                // (h - g) * x + (i - g) * y + (j - i - h + g) * x * y + g = z

                // mx + ny + kxy + l = z
                // p = vec3(a + rd, b + re, c + rf);

                // m*(a + rd) + n*(b + re) + k*(a + rd)*(b + re) + l = c + rf
                // m*a + dm*r + n*b + en*r + k*(ab + are + rdb + rdre) + l - c - rf = 0

                // m*a + dm*r + n*b + en*r + k*ab + kare + krdb + krdre + l - c - rf = 0
                // kder^2 + dm*r + en*r + kare + krdb - rf + k*ab + m*a + n*b + l - c = 0
                // (kde)r^2 + (dm+en+kae+kdb-f)*r + k*ab + m*a + n*b + l - c = 0
                float rayLength = min(nextLength.x, nextLength.y);
                float maxHeight = 1.0 + stepDir.z * rayLength;
                if (max(max(heights.x, heights.y), max(heights.z, heights.w)) > maxHeight) {
                    vec4 surface = vec4(heights.z - heights.w, heights.x - heights.w, heights.y - heights.x - heights.z + heights.w, heights.w);
                    vec3 hitCheck = vec3(
                        surface.z * stepDir.x * stepDir.y,
                        stepDir.x * surface.x + stepDir.y * surface.y + surface.z * (origin.x * stepDir.y + origin.y * stepDir.x) - stepDir.z,
                        surface.z * origin.x * origin.y + surface.x * origin.x + surface.y * origin.y + surface.w - 1.0
                    );
                    float revY = 1.0 / hitCheck.y;
                    float possibleHit = -1.0;
                    if (abs(hitCheck.x * revY) < eps) {
                        possibleHit = -hitCheck.z * revY - hitCheck.z * hitCheck.z * hitCheck.x * (revY * revY * revY) - minLength;
                    } else {
                        float delta = hitCheck.y * hitCheck.y - 4.0 * hitCheck.x * hitCheck.z;
                        if (delta > 0.0) {
                            vec2 possibleHits = (sqrt(delta) * vec2(1.0, -1.0) - hitCheck.y) / (2.0 * hitCheck.x) - minLength;
                            possibleHit = uintBitsToFloat(min(floatBitsToUint(possibleHits.x), floatBitsToUint(possibleHits.y)));
                        }
                    }
                    if (floatBitsToUint(possibleHit) < floatBitsToUint(rayLength - minLength)) {
                        minLength = possibleHit + minLength;
                        break;
                    }
                }
                ivec2 nextPixel = (floatBitsToInt(vec2(rayLength) - nextLength) >> 31) + 1;
                nextLength += nextPixel * stepLength;
                sampleTexel += nextPixel * dirSigned;
                sampleTexel -= ivec2(greaterThanEqual(uvec2(sampleTexel), uvec2(tileSize))) * tileSize * dirSigned;
                heights = heightGather(normals, sampleTexel + basicTexel, tileSize, maxTexel);
                origin -= nextPixel * dirSigned;
                minLength = rayLength;
            }
            parallaxOffset = -stepDir.z * minLength;
            parallaxCoord += minLength * stepDir.xy * albedoTexelSize;
            parallaxCoord.st = clampCoordRange((parallaxCoord.st - coordRange.xy) * quadSize, coordRange);
        }
        return parallaxCoord;
    }

    vec2 commonParallax(
        vec2 coord, vec3 viewPos, mat3 tbnMatrix, vec2 textureScale, vec4 coordRange, vec2 quadSize, vec2 albedoTexSize, vec2 albedoTexelSize, inout float parallaxOffset
    ) {
        vec3 parallaxCoord = vec3(coord, 1.0);

        #ifdef SMOOTH_PARALLAX
            coord += smoothParallaxOffset * 0.5 * albedoTexelSize;
        #endif
        vec2 firstCoord = (coord - coordRange.xy) * quadSize;
        #ifdef SMOOTH_PARALLAX
            vec2 quadTexelSize = 0.499 * albedoTexelSize * quadSize;
            vec2 coord00 = clampCoordRange(firstCoord - quadTexelSize, coordRange) * albedoTexSize;
            vec4 sh = heightGather(normals, firstCoord, coord00, coordRange, quadTexelSize, albedoTexSize);
            float startHeight = dot(sh, vec4(0.25));
        #else
            float startHeight = textureLod(normals, parallaxCoord.st, 0.0).a;
            startHeight += clamp(1.0 - startHeight * 1e+10, 0.0, 1.0);
        #endif

        if (startHeight < 1.0) {
            parallaxCoord.st = firstCoord;
            vec3 viewVector = viewPos * tbnMatrix;
            viewVector.xy *= textureScale;
            vec3 stepSize = viewVector / (PARALLAX_QUALITY * abs(viewVector.z));
            stepSize.xy *= PARALLAX_DEPTH * 0.2 * quadSize;
            float stepScale = 2.0 / PARALLAX_QUALITY;

            for (int i = 0; i < PARALLAX_QUALITY; i++) {
                parallaxCoord += stepSize * stepScale;
                #ifdef SMOOTH_PARALLAX
                    float sampleHeight = bilinearHeightSample(normals, parallaxCoord.st, coordRange, quadTexelSize, albedoTexSize);
                #else
                    float sampleHeight = textureLod(normals, clampCoordRange(parallaxCoord.st, coordRange), 0.0).a;
                    sampleHeight += clamp(1.0 - sampleHeight * 1e+10, 0.0, 1.0);
                #endif
                if (sampleHeight > parallaxCoord.z) {
                    break;
                }
                stepScale += 2.0 / PARALLAX_QUALITY;
            }
            parallaxCoord -= stepSize * stepScale;
            stepSize *= 0.5;
            for (int i = 0; i < PARALLAX_MAX_REFINEMENTS; i++) {
                parallaxCoord += stepSize * stepScale;
                #ifdef SMOOTH_PARALLAX
                    float sampleHeight = bilinearHeightSample(normals, parallaxCoord.st, coordRange, quadTexelSize, albedoTexSize);
                #else
                    float sampleHeight = textureLod(normals, clampCoordRange(parallaxCoord.st, coordRange), 0.0).a;
                    sampleHeight += clamp(1.0 - sampleHeight * 1e+10, 0.0, 1.0);
                #endif
                if (sampleHeight > parallaxCoord.z) {
                    parallaxCoord -= stepSize * stepScale;
                    stepSize *= 0.5;
                }
            }
            parallaxCoord += 2.0 * stepSize * stepScale;
            #ifdef SMOOTH_PARALLAX
                parallaxCoord.st -= smoothParallaxOffset * 0.5 * albedoTexelSize * quadSize;
            #endif
            parallaxCoord.st = clampCoordRange(parallaxCoord.st, coordRange);
        }
        parallaxOffset = 1.0 - parallaxCoord.z;
        return parallaxCoord.st;
    }
#endif
