// Embedded video: On2 VP6, as Flash 8 movies carry it, with or without alpha.
// Follows the decoder of the NihAV project (Kostya Shishkov, MIT licence).
import std;
import math;
import swf;
import image;
import video;

const NZ_PROBS: u8[2] = [
    162, 164];
const RAW_PROBS: u8[16] = [
    247, 210, 135, 68, 138, 220, 239, 246, 244, 184, 201, 44, 173, 221, 239, 253];
const TREE_PROBS: u8[14] = [
    225, 146, 172, 147, 214, 39, 156, 204, 170, 119, 235, 140, 230, 228];
const ZERO_RUN_PROBS: u8[28] = [
    198, 197, 196, 146, 198, 204, 169, 142, 130, 136, 149, 149, 191, 249, 135, 201, 181, 154, 98, 117, 132, 126, 146, 169, 184, 240, 246, 254];
const HAS_NZ: u8[2] = [
    237, 231];
const HAS_SIGN: u8[2] = [
    246, 243];
const HAS_TREE: u8[14] = [
    253, 253, 254, 254, 254, 254, 254, 245, 253, 254, 254, 254, 254, 254];
const HAS_RAW: u8[16] = [
    254, 254, 254, 254, 254, 250, 250, 252, 254, 254, 254, 254, 254, 251, 251, 254];
const HAS_COEF: u8[22] = [
    146, 255, 181, 207, 232, 243, 238, 251, 244, 250, 249, 179, 255, 214, 240, 250, 255, 244, 255, 255, 255, 255];
const HAS_SCAN: u8[64] = [
    0, 132, 132, 159, 153, 151, 161, 170, 164, 162, 136, 110, 103, 114, 129, 118, 124, 125, 132, 136, 114, 110, 142, 135, 134, 123, 143, 126, 153,
    183, 166, 161, 171, 180, 179, 164, 203, 218, 225, 217, 215, 206, 203, 217, 229, 241, 248, 243, 253, 255, 253, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255];
const HAS_RUN: u8[28] = [
    219, 246, 238, 249, 232, 239, 249, 255, 248, 253, 239, 244, 241, 248, 198, 232, 251, 253, 219, 241, 253, 255, 248, 249, 244, 238, 251, 255];
const AC_PROBS: u8[396] = [
    227, 246, 230, 247, 244, 255, 255, 255, 255, 255, 255, 255, 255, 209, 231, 231, 249, 249, 253, 255, 255, 255, 255, 255, 225, 242, 241, 251, 253,
    255, 255, 255, 255, 255, 255, 241, 253, 252, 255, 255, 255, 255, 255, 255, 255, 255, 248, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 240, 255, 248, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 240, 253, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 206, 203, 227, 239, 247, 255, 253, 255, 255, 255, 255, 207, 199,
    220, 236, 243, 252, 252, 255, 255, 255, 255, 212, 219, 230, 243, 244, 253, 252, 255, 255, 255, 255, 236, 237, 247, 252, 253, 255, 255, 255, 255,
    255, 255, 240, 240, 248, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 230, 233, 249, 255, 255,
    255, 255, 255, 255, 255, 255, 238, 238, 250, 255, 255, 255, 255, 255, 255, 255, 255, 248, 251, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 225, 239, 227, 231, 244, 253, 243, 255, 255, 253, 255, 232, 234, 224, 228, 242, 249, 242, 252, 251, 251, 255, 235, 249, 238, 240,
    251, 255, 249, 255, 253, 253, 255, 249, 253, 251, 250, 255, 255, 255, 255, 255, 255, 255, 251, 250, 249, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 243, 244, 250, 250, 255, 255, 255, 255, 255, 255, 255, 249, 248, 250, 253, 255, 255, 255,
    255, 255, 255, 255, 253, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255,
    255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255];
const DC_WEIGHTS: i16[30] = [
    122, 133, 133, 51, 142, -16, 0, 1, 0, 1, 0, 1, 78, 171, 169, 71, 221, -30, 139, 117, 214, 44, 246, -3, 168, 79, 210, 38, 203, 17];
const AC_BAND: u8[64] = [
    0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,
    5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5];
const BICUBIC: i16[544] = [
    0, 128, 0, 0, -3, 122, 9, 0, -4, 109, 24, -1, -5, 91, 45, -3, -4, 68, 68, -4, -3, 45, 91, -5, -1, 24, 109, -4, 0, 9, 122, -3, 0, 128, 0, 0, -4,
    124, 9, -1, -5, 110, 25, -2, -6, 91, 46, -3, -5, 69, 69, -5, -3, 46, 91, -6, -2, 25, 110, -5, -1, 9, 124, -4, 0, 128, 0, 0, -4, 123, 10, -1, -6,
    110, 26, -2, -7, 92, 47, -4, -6, 70, 70, -6, -4, 47, 92, -7, -2, 26, 110, -6, -1, 10, 123, -4, 0, 128, 0, 0, -5, 124, 10, -1, -7, 110, 27, -2, -7,
    91, 48, -4, -6, 70, 70, -6, -4, 48, 92, -8, -2, 27, 110, -7, -1, 10, 124, -5, 0, 128, 0, 0, -6, 124, 11, -1, -8, 111, 28, -3, -8, 92, 49, -5, -7,
    71, 71, -7, -5, 49, 92, -8, -3, 28, 111, -8, -1, 11, 124, -6, 0, 128, 0, 0, -6, 123, 12, -1, -9, 111, 29, -3, -9, 93, 50, -6, -8, 72, 72, -8, -6,
    50, 93, -9, -3, 29, 111, -9, -1, 12, 123, -6, 0, 128, 0, 0, -7, 124, 12, -1, -10, 111, 30, -3, -10, 93, 51, -6, -9, 73, 73, -9, -6, 51, 93, -10,
    -3, 30, 111, -10, -1, 12, 124, -7, 0, 128, 0, 0, -7, 123, 13, -1, -11, 112, 31, -4, -11, 94, 52, -7, -10, 74, 74, -10, -7, 52, 94, -11, -4, 31,
    112, -11, -1, 13, 123, -7, 0, 128, 0, 0, -8, 124, 13, -1, -12, 112, 32, -4, -12, 94, 53, -7, -10, 74, 74, -10, -7, 53, 94, -12, -4, 32, 112, -12,
    -1, 13, 124, -8, 0, 128, 0, 0, -9, 124, 14, -1, -13, 112, 33, -4, -13, 95, 54, -8, -11, 75, 75, -11, -8, 54, 95, -13, -4, 33, 112, -13, -1, 14,
    124, -9, 0, 128, 0, 0, -9, 123, 15, -1, -14, 113, 34, -5, -14, 95, 55, -8, -12, 76, 76, -12, -8, 55, 95, -14, -5, 34, 112, -13, -1, 15, 123, -9,
    0, 128, 0, 0, -10, 124, 15, -1, -14, 113, 34, -5, -15, 96, 56, -9, -13, 77, 77, -13, -9, 56, 96, -15, -5, 34, 113, -14, -1, 15, 124, -10, 0, 128,
    0, 0, -10, 123, 16, -1, -15, 113, 35, -5, -16, 98, 56, -10, -14, 78, 78, -14, -10, 56, 98, -16, -5, 35, 113, -15, -1, 16, 123, -10, 0, 128, 0, 0,
    -11, 124, 17, -2, -16, 113, 36, -5, -17, 98, 57, -10, -14, 78, 78, -14, -10, 57, 98, -17, -5, 36, 113, -16, -2, 17, 124, -11, 0, 128, 0, 0, -12,
    125, 17, -2, -17, 114, 37, -6, -18, 99, 58, -11, -15, 79, 79, -15, -11, 58, 99, -18, -6, 37, 114, -17, -2, 17, 125, -12, 0, 128, 0, 0, -12, 124,
    18, -2, -18, 114, 38, -6, -19, 99, 59, -11, -16, 80, 80, -16, -11, 59, 99, -19, -6, 38, 114, -18, -2, 18, 124, -12, 0, 128, 0, 0, -4, 118, 16, -2,
    -7, 106, 34, -5, -8, 90, 53, -7, -8, 72, 72, -8, -7, 53, 90, -8, -5, 34, 106, -7, -2, 16, 118, -4];
const SCAN_ORDER: u8[64] = [
    0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 4, 4, 4, 5, 5, 5, 5, 6, 6, 7, 7, 7, 7, 7, 8, 8, 9, 9, 9, 9, 9, 9, 10, 10, 11, 11, 11, 11, 11, 11, 12, 12,
    12, 12, 12, 12, 13, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15, 15, 15, 15, 15];
const SCAN_LACED: u8[64] = [
    0, 1, 0, 1, 1, 2, 5, 3, 2, 2, 2, 2, 4, 7, 8, 10, 9, 7, 5, 4, 2, 3, 5, 6, 8, 9, 11, 12, 13, 12, 11, 10, 9, 7, 5, 4, 6, 7, 9, 11, 12, 12, 13, 13,
    14, 12, 11, 9, 7, 9, 11, 12, 14, 14, 14, 15, 13, 11, 13, 15, 15, 15, 15, 15];
const DC_QUANTS: i16[64] = [
    47, 47, 47, 47, 45, 43, 43, 43, 43, 43, 42, 41, 41, 40, 40, 40, 40, 35, 35, 35, 35, 33, 33, 33, 33, 32, 32, 32, 27, 27, 26, 26, 25, 25, 24, 24,
    23, 23, 19, 19, 19, 19, 18, 18, 17, 16, 16, 16, 16, 16, 15, 11, 11, 11, 10, 10, 9, 8, 7, 5, 3, 3, 2, 2];
const AC_QUANTS: i16[64] = [
    94, 92, 90, 88, 86, 82, 78, 74, 70, 66, 62, 58, 54, 53, 52, 51, 50, 49, 48, 47, 46, 45, 44, 43, 42, 40, 39, 37, 36, 35, 34, 33, 32, 31, 30, 29,
    28, 27, 26, 25, 24, 23, 22, 21, 20, 19, 18, 17, 16, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1];
const FILTER_LIMITS: u8[64] = [
    14, 14, 13, 13, 12, 12, 10, 10, 10, 10, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 7, 7, 7, 7, 7, 7, 6, 6, 6,
    6, 6, 6, 5, 5, 5, 5, 4, 4, 4, 4, 4, 4, 4, 3, 3, 3, 3, 2];
const MODE_VQ: u8[960] = [
    9, 15, 32, 25, 7, 19, 9, 21, 1, 12, 14, 12, 3, 18, 14, 23, 3, 10, 0, 4, 48, 39, 1, 2, 11, 27, 29, 44, 7, 27, 1, 4, 0, 3, 1, 6, 1, 2, 0, 0, 21, 32,
    1, 2, 4, 10, 32, 43, 6, 23, 2, 3, 1, 19, 1, 6, 12, 21, 0, 7, 69, 83, 0, 0, 0, 2, 10, 29, 3, 12, 0, 1, 0, 3, 0, 3, 2, 2, 0, 0, 11, 20, 1, 4, 18,
    36, 43, 48, 13, 35, 0, 2, 0, 5, 3, 12, 1, 2, 0, 0, 70, 44, 0, 1, 2, 10, 37, 46, 8, 26, 0, 2, 0, 2, 0, 2, 0, 1, 0, 0, 8, 15, 0, 1, 8, 21, 74, 53,
    22, 42, 0, 1, 0, 2, 0, 3, 1, 2, 0, 0, 141, 42, 0, 0, 1, 4, 11, 24, 1, 11, 0, 1, 0, 1, 0, 2, 0, 0, 0, 0, 8, 19, 4, 10, 24, 45, 21, 37, 9, 29, 0, 3,
    1, 7, 11, 25, 0, 2, 0, 1, 46, 42, 0, 1, 2, 10, 54, 51, 10, 30, 0, 2, 0, 2, 0, 1, 0, 1, 0, 0, 28, 32, 0, 0, 3, 10, 75, 51, 14, 33, 0, 1, 0, 2, 0,
    1, 1, 2, 0, 0, 100, 46, 0, 1, 3, 9, 21, 37, 5, 20, 0, 1, 0, 2, 1, 2, 0, 1, 0, 0, 27, 29, 0, 1, 9, 25, 53, 51, 12, 34, 0, 1, 0, 3, 1, 5, 0, 2, 0,
    0, 80, 38, 0, 0, 1, 4, 69, 33, 5, 16, 0, 1, 0, 1, 0, 0, 0, 1, 0, 0, 16, 20, 0, 0, 2, 8, 104, 49, 15, 33, 0, 1, 0, 1, 0, 1, 1, 1, 0, 0, 194, 16, 0,
    0, 1, 1, 1, 9, 1, 3, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 41, 22, 1, 0, 1, 31, 0, 0, 0, 0, 0, 1, 1, 7, 0, 1, 98, 25, 4, 10, 123, 37, 6, 4, 1, 27, 0, 0,
    0, 0, 5, 8, 1, 7, 0, 1, 12, 10, 0, 2, 26, 14, 14, 12, 0, 24, 0, 0, 0, 0, 55, 17, 1, 9, 0, 36, 5, 7, 1, 3, 209, 5, 0, 0, 0, 27, 0, 0, 0, 0, 0, 1,
    0, 1, 0, 1, 0, 0, 0, 0, 2, 5, 4, 5, 0, 121, 0, 0, 0, 0, 0, 3, 2, 4, 1, 4, 2, 2, 0, 1, 175, 5, 0, 1, 0, 48, 0, 0, 0, 0, 0, 2, 0, 1, 0, 2, 0, 1, 0,
    0, 83, 5, 2, 3, 0, 102, 0, 0, 0, 0, 1, 3, 0, 2, 0, 1, 0, 0, 0, 0, 233, 6, 0, 0, 0, 8, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 1, 0, 0, 34, 16, 112, 21,
    1, 28, 0, 0, 0, 0, 6, 8, 1, 7, 0, 3, 2, 5, 0, 2, 159, 35, 2, 2, 0, 25, 0, 0, 0, 0, 3, 6, 0, 5, 0, 1, 4, 4, 0, 1, 75, 39, 5, 7, 2, 48, 0, 0, 0, 0,
    3, 11, 2, 16, 1, 4, 7, 10, 0, 2, 212, 21, 0, 1, 0, 9, 0, 0, 0, 0, 1, 2, 0, 2, 0, 0, 2, 2, 0, 0, 4, 2, 0, 0, 0, 172, 0, 0, 0, 0, 0, 1, 0, 2, 0, 0,
    2, 0, 0, 0, 187, 22, 1, 1, 0, 17, 0, 0, 0, 0, 3, 6, 0, 4, 0, 1, 4, 4, 0, 1, 133, 6, 1, 2, 1, 70, 0, 0, 0, 0, 0, 2, 0, 4, 0, 3, 1, 1, 0, 0, 251, 1,
    0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 3, 2, 3, 0, 2, 0, 2, 0, 0, 11, 4, 1, 4, 0, 2, 3, 2, 0, 4, 49, 46, 3, 4, 7, 31, 42, 41, 0,
    0, 2, 6, 1, 7, 1, 4, 2, 4, 0, 1, 26, 25, 1, 1, 2, 10, 67, 39, 0, 0, 1, 1, 0, 14, 0, 2, 31, 26, 1, 6, 103, 46, 1, 2, 2, 10, 33, 42, 0, 0, 1, 4, 0,
    3, 0, 1, 1, 3, 0, 0, 14, 31, 9, 13, 14, 54, 22, 29, 0, 0, 2, 6, 4, 18, 6, 13, 1, 5, 0, 1, 85, 39, 0, 0, 1, 9, 69, 40, 0, 0, 0, 1, 0, 3, 0, 1, 2,
    3, 0, 0, 31, 28, 0, 0, 3, 14, 130, 34, 0, 0, 0, 1, 0, 3, 0, 1, 3, 3, 0, 1, 171, 25, 0, 0, 1, 5, 25, 21, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 17,
    21, 68, 29, 6, 15, 13, 22, 0, 0, 6, 12, 3, 14, 4, 10, 1, 7, 0, 3, 51, 39, 0, 1, 2, 12, 91, 44, 0, 0, 0, 2, 0, 3, 0, 1, 2, 3, 0, 1, 81, 25, 0, 0,
    2, 9, 106, 26, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 0, 0, 140, 37, 0, 1, 1, 8, 24, 33, 0, 0, 1, 2, 0, 2, 0, 1, 1, 2, 0, 0, 14, 23, 1, 3, 11, 53, 90, 31,
    0, 0, 0, 3, 1, 5, 2, 6, 1, 2, 0, 0, 123, 29, 0, 0, 1, 7, 57, 30, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 13, 14, 0, 0, 4, 20, 175, 20, 0, 0, 0, 1, 0,
    1, 0, 1, 1, 1, 0, 0, 202, 23, 0, 0, 1, 3, 2, 9, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0];
const XMITTED: u8[60] = [
    42, 69, 2, 1, 7, 1, 42, 44, 22, 6, 3, 1, 2, 0, 5, 1, 1, 0, 0, 0, 8, 229, 1, 1, 8, 0, 0, 0, 0, 0, 2, 1, 1, 0, 0, 0, 1, 1, 0, 0, 35, 122, 1, 1, 6,
    1, 34, 46, 0, 0, 2, 1, 1, 0, 1, 0, 1, 1, 0, 0];
const ADD_PROBS: u8[72] = [
    159, 128, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 165, 145, 128, 0, 0, 0, 0, 0, 0, 0, 0, 0, 173, 148, 140, 128, 0, 0, 0, 0, 0, 0, 0, 0, 176, 155, 140, 135,
    128, 0, 0, 0, 0, 0, 0, 0, 180, 157, 141, 134, 130, 128, 0, 0, 0, 0, 0, 0, 254, 254, 243, 230, 196, 177, 153, 140, 133, 130, 129, 128];

const COEF_BASE: i64[6] = [5, 7, 11, 19, 35, 67];
const ADD_BITS: i64[6] = [1, 2, 3, 4, 5, 11];
const LONG_ORDER: i64[7] = [0, 1, 2, 7, 6, 5, 4];

// Where each probability sits in a stream's model; alpha has a model of its own.
let M_NZ = 0; let M_SIGN = 2; let M_RAW = 4; let M_TREE = 20; let M_RUN = 34; let M_DC = 62; let M_AC = 84; let M_SENT = 480; let M_ORDER = 540; let M_ZIG = 604; let M_MODE = 668; let M_DCT = 968;
let MODEL = 1000;
var md: u8[>..];
var mo = 0;                                    // the model in use

// ---- the arithmetic decoder: 0 reads headers, 1 coefficients -------------------------

struct Arith { p: i64, end: i64, v: i64, range: i64, bits: i64 }
var ar: Arith[2];
fn ar_open(k: i64, p: i64, end: i64) {
    var v = 0;
    for i in 4 { v = v << 8 | (if p + i < end { D[p + i] as i64 } else { 0 }); }
    ar[k] = Arith { p + 4, end, v, 255, 8 };
}
fn bit(k: i64, prob: i64) -> bool {
    let a .= ar[k];
    while a.range < 128 {
        a.range <<= 1; a.v = a.v << 1 & 0xFFFFFFFF; a.bits--;
        if a.bits <= 0 { if a.p < a.end { a.v |= D[a.p] as i64; a.p++; } a.bits = 8; }
    }
    let split = 1 + ((a.range - 1) * prob >> 8);
    if a.v < split << 24 { a.range = split; return false; }
    a.range -= split;
    a.v -= split << 24;
    true
}
fn bits(k: i64, n: i64) -> i64 { var v = 0; for i in n { v = v << 1 | (if bit(k, 128) { 1 } else { 0 }); } v }
fn prob7() -> u8 { let v = bits(0, 7); (if v == 0 { 1 } else { v << 1 }) as! u8 }

// ---- one picture ----------------------------------------------------------------------------

var is_intra = false; var is_gold = false; var quant = 0; var multi = false; var huff = false; var part2 = 0; var laced = false;
var version = 0; var profile = 0; var use_pm = false; var loop_filter = false; var auto_pm = false; var var_limit = 0; var mv_limit = 0; var bicubic = false; var alpha_filter = 16;
fn header(s: Film&, p: i64, end: i64) -> bool {
    vp = p; vbit = 0; vend = end; vfail = false;
    is_intra = vget(1) == 0;
    is_gold = is_intra;
    quant = vget(6);
    multi = vget(1) == 1;
    if !is_intra { version = s.ver & 15; profile = s.ver >> 4 & 3; laced = s.ver >> 6 & 1 == 1; }
    if is_intra {
        version = vget(5); profile = vget(2); laced = vget(1) == 1;
        if version < 6 || version > 8 || profile != 0 && profile != 3 { return false; }
        s.ver = version | profile << 4 | (if laced { 64 } else { 0 });
    }
    part2 = 0;
    if multi || profile == 0 { part2 = vget(16); multi = true; if part2 <= (if is_intra { 6 } else { 2 }) || p + part2 >= end { return false; } }
    if vfail { return false; }
    ar_open(0, vp, end);
    loop_filter = false;
    if is_intra {
        let mh = bits(0, 8); let mw = bits(0, 8);
        bits(0, 16); bits(0, 2);
        if mw == 0 || mh == 0 { return false; }
        if s.mw != mw || s.mh != mh || s.off < 0 {
            s.mw = mw; s.mh = mh;
            s.off = planes.len; s.cur = -1; s.gold = -1; s.gold_a = -1;
            planes.resize(s.off + plane_size(s) * 4, 0);
        }
    } else {
        is_gold = bit(0, 128);
        if profile == 3 {
            loop_filter = bit(0, 128);
            if loop_filter && bit(0, 128) { return false; }
            if version == 8 { use_pm = bit(0, 128); }
        }
    }
    if profile == 3 && (is_intra || use_pm) {
        auto_pm = bit(0, 128);
        if auto_pm { var_limit = bits(0, 5); if version != 8 { var_limit <<= 5; } mv_limit = bits(0, 3); } else { bicubic = bit(0, 128); }
        alpha_filter = if version == 8 { bits(0, 4) } else { 16 };
    }
    huff = bit(0, 128);
    true
}
fn reset_scan() {
    for i in 64 { md[mo + M_ORDER + i] = if laced { SCAN_LACED[i] } else { SCAN_ORDER[i] }; md[mo + M_ZIG + i] = ZIGZAG[i]; }
}
fn reset_models() {
    for c in 2 {
        md[mo + M_NZ + c] = NZ_PROBS[c]; md[mo + M_SIGN + c] = 128;
        for i in 8 { md[mo + M_RAW + c * 8 + i] = RAW_PROBS[c * 8 + i]; }
        for i in 7 { md[mo + M_TREE + c * 7 + i] = TREE_PROBS[c * 7 + i]; }
        for i in 14 { md[mo + M_RUN + c * 14 + i] = ZERO_RUN_PROBS[c * 14 + i]; }
    }
    for i in 60 { md[mo + M_SENT + i] = XMITTED[i]; }
    reset_scan();
}
fn mode_models() -> bool {
    for c in 3 {
        let at_ = mo + M_SENT + c * 20;
        if bit(0, 174) { let k = bits(0, 4); for i in 20 { md[at_ + (i ^ 1)] = MODE_VQ[(c * 16 + k) * 20 + i]; } }
        if bit(0, 254) {
            for i in 20 {
                if !bit(0, 205) { continue; }
                let neg = bit(0, 128);
                var d = 0;
                if !bit(0, 171) { d = if bit(0, 83) { 1 } else { 2 }; }
                else if !bit(0, 199) { d = if bit(0, 140) { 3 } else if bit(0, 125) { 4 } else if bit(0, 104) { 5 } else { 6 }; }
                else { d = bits(0, 7); }
                let v = md[at_ + (i ^ 1)] as i64 + (if neg { -4 * d } else { 4 * d });
                if v < 0 || v > 255 { return false; }
                md[at_ + (i ^ 1)] = v as! u8;
            }
        }
    }
    fn share(p: i64, total: i64) -> i64 { (255 * p / (1 + total)) & 255 }
    for c in 3 {
        for m in 10 {
            let s = mo + M_SENT + c * 20; let o = mo + M_MODE + (c * 10 + m) * 10;
            var n: i64[10] = [0; 10];
            var total = 0;
            for i in 10 { if i != m { n[i] = 100 * (md[s + i * 2] as i64); total += n[i]; } }
            let sum = md[s + m * 2] as i64 + md[s + m * 2 + 1];
            let i0 = n[0] + n[2]; let i1 = n[3] + n[4]; let g0 = n[5] + n[6]; let g1 = n[8] + n[9]; let mix_ = n[1] + n[7];
            md[o + 9] = (255 - share(md[s + m * 2 + 1], sum)) as! u8;
            md[o] = (1 + share(i0 + i1, total)) as! u8; md[o + 1] = (1 + share(i0, i0 + i1)) as! u8; md[o + 2] = (1 + share(mix_, mix_ + g0 + g1)) as! u8;
            md[o + 3] = (1 + share(n[0], i0)) as! u8; md[o + 4] = (1 + share(n[3], i1)) as! u8; md[o + 5] = (1 + share(n[1], mix_)) as! u8;
            md[o + 6] = (1 + share(g0, g0 + g1)) as! u8; md[o + 7] = (1 + share(n[5], g0)) as! u8; md[o + 8] = (1 + share(n[8], g1)) as! u8;
        }
    }
    true
}
fn mv_models() {
    for c in 2 { if bit(0, HAS_NZ[c]) { md[mo + M_NZ + c] = prob7(); } if bit(0, HAS_SIGN[c]) { md[mo + M_SIGN + c] = prob7(); } }
    for i in 14 { if bit(0, HAS_TREE[i]) { md[mo + M_TREE + i] = prob7(); } }
    for i in 16 { if bit(0, HAS_RAW[i]) { md[mo + M_RAW + i] = prob7(); } }
}
fn coef_models() {
    var last: u8[11] = [128; 11];
    for i in 22 {
        if bit(0, HAS_COEF[i]) { last[i % 11] = prob7(); md[mo + M_DC + i] = last[i % 11]; }
        else if is_intra { md[mo + M_DC + i] = last[i % 11]; }
    }
    if bit(0, 128) {
        for i in 1..64 { if bit(0, HAS_SCAN[i]) { md[mo + M_ORDER + i] = bits(0, 4) as! u8; } }
        var k = 1;
        for b in 16 { for i in 1..64 { if md[mo + M_ORDER + i] == b { md[mo + M_ZIG + k] = ZIGZAG[i]; k++; } } }
    } else { reset_scan(); }
    for i in 28 { if bit(0, HAS_RUN[i]) { md[mo + M_RUN + i] = prob7(); } }
    for i in 396 {
        if bit(0, AC_PROBS[i]) { last[i % 11] = prob7(); md[mo + M_AC + i] = last[i % 11]; }
        else if is_intra { md[mo + M_AC + i] = last[i % 11]; }
    }
    for p in 2 { for i in 3 { for k in 5 {
        md[mo + M_DCT + (p * 3 + i) * 5 + k] = clamp((md[mo + M_DC + p * 11 + k] as i64 * DC_WEIGHTS[(k * 3 + i) * 2] + 128 >> 8) + DC_WEIGHTS[(k * 3 + i) * 2 + 1], 1, 255) as! u8;
    } } }
}

// ---- coefficients --------------------------------------------------------------------------------

var co: i64[64] = [0; 64];
var left_ctx: u8[4] = [0; 4];
var top_ctx: u8[>..];                          // luma or alpha, then the two chroma planes
var ac_q = 0; var dc_q = 0;
fn large(k: i64, at_: i64) -> i64 {            // a token above 4, sign included
    let c = if !bit(k, md[at_ + 6]) { if bit(k, md[at_ + 7]) { 1 } else { 0 } } else if !bit(k, md[at_ + 8]) { if bit(k, md[at_ + 9]) { 3 } else { 2 } } else if bit(k, md[at_ + 10]) { 5 } else { 4 };
    var add = 0;
    for i in 12 { let p = ADD_PROBS[c * 12 + i]; if p == 128 { break; } add = add << 1 | (if bit(k, p) { 1 } else { 0 }); }
    let v = COEF_BASE[c] + add;
    if bit(k, 128) { -v } else { v }
}
fn token(k: i64, at_: i64, tail: i64, is_dc: bool, maybe_zero: bool) -> i64 {      // 100000 ends the block
    if maybe_zero && !bit(k, md[at_]) { return if is_dc || bit(k, md[at_ + 1]) { 0 } else { 100000 }; }
    if !bit(k, md[at_ + 2]) { return if bit(k, 128) { -1 } else { 1 }; }
    if !bit(k, md[at_ + 3]) {
        let v = if !bit(k, md[at_ + 4]) { 2 } else if bit(k, md[tail + 5]) { 4 } else { 3 };
        return if bit(k, 128) { -v } else { v };
    }
    large(k, tail)
}
fn coefs(k: i64, p: i64, ctx: i64, top: i64) -> bool {
    let dcv = mo + M_DC + p * 11;
    co[0] = token(k, mo + M_DCT + (p * 3 + top_ctx[top] as i64 + left_ctx[ctx]) * 5, dcv, true, true);
    var last = co[0];
    var i = 1;
    while i < 64 {
        let at_ = mo + M_AC + min(abs(last), 2) * 132 + p * 66 + AC_BAND[i] as i64 * 11;
        let v = token(k, at_, at_, false, i == 1 || last != 0);
        if v == 100000 { break; }
        co[md[mo + M_ZIG + i]] = ((v * ac_q) as! i16) as i64;
        i++;
        last = v;
        if v == 0 {
            let r = mo + M_RUN + (if i >= 7 { 14 } else { 0 });
            if !bit(k, md[r]) { i += if !bit(k, md[r + 1]) { if bit(k, md[r + 2]) { 1 } else { 0 } } else if bit(k, md[r + 3]) { 3 } else { 2 }; }
            else if !bit(k, md[r + 4]) { i += if !bit(k, md[r + 5]) { if bit(k, md[r + 6]) { 5 } else { 4 } } else if bit(k, md[r + 7]) { 7 } else { 6 }; }
            else { i += 8; for q in 6 { if bit(k, md[r + 8 + q]) { i += 1 << q; } } }
            if i > 64 { return false; }
        }
    }
    let c: u8 = if co[0] != 0 { 1 } else { 0 };
    left_ctx[ctx] = c;
    top_ctx[top] = c;
    true
}

// Some streams code their coefficients with Huffman codes built from the same
// probabilities. Trees: 0..1 DC, 2..25 AC by plane, last value and band, 26..27 runs.
var hc: i32[336] = [0; 336]; var hb: i32[336] = [0; 336];
struct HN { w: i64, sym: i64, a: i64, b: i64 }
var hn: HN[>..];
recursive fn hcodes(t: i64, n: i64, code: i64, len: i64) {
    if hn[n].sym >= 0 { hc[t * 12 + hn[n].sym] = code as! i32; hb[t * 12 + hn[n].sym] = len as! i32; return; }
    hcodes(t, hn[n].a, code << 1, len + 1);
    hcodes(t, hn[n].b, code << 1 | 1, len + 1);
}
fn hbuild(t: i64, w: const i64[:]) {
    hn.clear();
    var i = w.len - 1;
    while i >= 0 {
        var at_ = hn.len;
        for j in hn.len { if hn[j].w > w[i] { at_ = j; break; } }
        hn.insert_at(at_, HN { w[i], i, 0, 0 });
        i--;
    }
    var low = 0;
    for q in w.len - 1 {
        let n = HN { hn[low].w + hn[low + 1].w, -1, low, low + 1 };
        low += 2;
        var at_ = low;
        while at_ < hn.len && hn[at_].w < n.w { at_++; }
        hn.insert_at(at_, n);
    }
    for j in 12 { hb[t * 12 + j] = 0; }
    hcodes(t, hn.len - 1, 0, 0);
}
fn wt(a: i64, b: i64) -> i64 { max(1, a * b >> 8) }
fn htoken_tree(t: i64, at_: i64) {
    var p: i64[11] = [0; 11]; var n: i64[11] = [0; 11];
    for i in 11 { p[i] = md[at_ + i]; n[i] = 255 - p[i]; }
    var w: i64[12] = [0; 12];
    w[11] = wt(p[0], p[1]); w[0] = wt(p[0], n[1]); w[1] = wt(n[0], p[2]);
    let lv = wt(n[0], n[2]); let two = wt(lv, p[3]); let hl = wt(lv, n[3]);
    w[2] = wt(two, p[4]);
    let r34 = wt(two, n[4]);
    w[3] = wt(r34, p[5]); w[4] = wt(r34, n[5]);
    let c1 = wt(hl, p[6]); let c34 = wt(hl, n[6]);
    w[5] = wt(c1, p[7]); w[6] = wt(c1, n[7]);
    let c3 = wt(c34, p[8]); let c4 = wt(c34, n[8]);
    w[7] = wt(c3, p[9]); w[8] = wt(c3, n[9]); w[9] = wt(c4, p[10]); w[10] = wt(c4, n[10]);
    hbuild(t, w);
}
fn hrun_tree(t: i64, at_: i64) {
    var p: i64[8] = [0; 8]; var n: i64[8] = [0; 8];
    for i in 8 { p[i] = md[at_ + i]; n[i] = 255 - p[i]; }
    var w: i64[9] = [0; 9];
    let a = wt(p[0], p[1]); w[0] = wt(a, p[2]); w[1] = wt(a, n[2]);
    let b = wt(p[0], n[1]); w[2] = wt(b, p[3]); w[3] = wt(b, n[3]);
    let c = wt(n[0], p[4]); w[8] = wt(n[0], n[4]);
    let d = wt(c, p[5]); let e = wt(c, n[5]);
    w[4] = wt(d, p[6]); w[5] = wt(d, n[6]); w[6] = wt(e, p[7]); w[7] = wt(e, n[7]);
    hbuild(t, w);
}
fn hread(t: i64) -> i64 {
    let v = vpeek(16);
    for i in 12 { let n = hb[t * 12 + i] as i64; if n > 0 && v >> (16 - n) == hc[t * 12 + i] { vskip(n); return i; } }
    vfail = true;
    11
}
fn htoken(t: i64) -> i64 {
    let k = hread(t);
    if k == 0 { return 0; }
    if k > 10 { return 100000; }
    let v = if k < 5 { k } else { COEF_BASE[k - 5] + vget(ADD_BITS[k - 5]) };
    if vget(1) == 1 { -v } else { v }
}
fn hskip() -> i64 { match vget(2) { 0 => 0, 1 => 1, 2 => vget(2) + 2, _ => if vget(1) == 1 { vget(6) + 10 } else { vget(2) + 6 } } }
var dc_run: i64[2] = [0; 2]; var ac_run: i64[2] = [0; 2];
fn hcoefs(p: i64) -> bool {
    var last = 0;
    if dc_run[p] == 0 {
        let v = htoken(p);
        if v == 100000 { return !vfail; }
        last = v; co[0] = v;
        if v == 0 { dc_run[p] = hskip(); }
    } else { dc_run[p] -= 1; }
    if ac_run[p] > 0 { ac_run[p] -= 1; return true; }
    var i = 1;
    while i < 64 {
        let v = htoken(2 + (p * 3 + min(abs(last), 2)) * 4 + min(AC_BAND[i] as i64, 3));
        if vfail { return false; }
        if v == 100000 { if i == 1 { ac_run[p] = hskip(); } break; }
        co[md[mo + M_ZIG + i]] = ((v * ac_q) as! i16) as i64;
        i++;
        last = v;
        if v == 0 { let r = hread(if i >= 7 { 27 } else { 26 }); i += if r < 8 { r } else { vget(6) + 8 }; if i > 64 { return false; } }
    }
    true
}

// ---- blocks ---------------------------------------------------------------------------------------------

inline fn m16(a: i64, b: i64) -> i64 { a * b >> 16 }
fn idct_line(o: i64, st: i64, bias: i64, sh: i64) {
    let s0 = co[o]; let s1 = co[o + st]; let s2 = co[o + 2 * st]; let s3 = co[o + 3 * st]; let s4 = co[o + 4 * st]; let s5 = co[o + 5 * st]; let s6 = co[o + 6 * st]; let s7 = co[o + 7 * st];
    let a = m16(64277, s1) + m16(12785, s7); let b = m16(12785, s1) - m16(64277, s7);
    let c = m16(54491, s3) + m16(36410, s5); let d = m16(54491, s5) - m16(36410, s3);
    let a1 = m16(46341, a - c); let b1 = m16(46341, b - d);
    let c2 = a + c; let d2 = b + d;
    let e = m16(46341, s0 + s4) + bias; let f = m16(46341, s0 - s4) + bias;
    let g = m16(60547, s2) + m16(25080, s6); let h = m16(25080, s2) - m16(60547, s6);
    let e1 = e - g; let g1 = e + g; let a2 = f + a1; let f1 = f - a1; let b2 = b1 - h; let h1 = b1 + h;
    co[o] = (g1 + c2) >> sh; co[o + 7 * st] = (g1 - c2) >> sh; co[o + st] = (a2 + h1) >> sh; co[o + 2 * st] = (a2 - h1) >> sh;
    co[o + 3 * st] = (e1 + d2) >> sh; co[o + 4 * st] = (e1 - d2) >> sh; co[o + 5 * st] = (f1 + b2) >> sh; co[o + 6 * st] = (f1 - b2) >> sh;
}
fn put_coefs(at_: i64, stride: i64, intra: bool) {
    for y in 8 { idct_line(y * 8, 1, 0, 0); }
    for x in 8 { idct_line(x, 8, 8, 4); }
    for y in 8 { for x in 8 { let i = at_ + y * stride + x; planes[i] = clamp(co[y * 8 + x] + (if intra { 128 } else { planes[i] as i64 }), 0, 255) as! u8; } }
}
var bl: i64[192] = [0; 192];                   // 12 x 12 pixels around a block, in rows of 16
var half: i64[176] = [0; 176];
fn smooth_edge(o0: i64, step: i64, stride: i64, limit: i64) {
    var o = o0;
    for i in 12 {
        let b = bl[o - step]; let c = bl[o];
        var d = (bl[o - step * 2] - bl[o + step] + 3 * (c - b) + 4) >> 3;
        if abs(d) >= 2 * limit { d = 0; } else if abs(d) >= limit { d = if d < 0 { -d - 2 * limit } else { -d + 2 * limit }; }
        bl[o - step] = clamp(b + d, 0, 255);
        bl[o] = clamp(c - d, 0, 255);
        o += stride;
    }
}
fn quot(a: i64, b: i64) -> i64 { if a < 0 { -(-a / b) } else { a / b } }
fn predict(src: i64, dst: i64, w: i64, h: i64, x: i64, y: i64, vx: i64, vy: i64, luma: bool) {
    let sh = if luma { 2 } else { 3 };
    let sx = vx >> sh; let sy = vy >> sh;
    let mx = if luma { (vx & 3) << 1 } else { vx & 7 }; let my = if luma { (vy & 3) << 1 } else { vy & 7 };
    let bx = x + sx - 2; let by = y + sy - 2;
    let inside = bx >= 0 && by >= 0 && bx + 12 <= w && by + 12 <= h;
    for j in 12 {
        let row = src + (if inside { by + j } else { clamp(by + j, 0, h - 1) }) * w;
        for i in 12 { bl[j * 16 + i] = planes[row + (if inside { bx + i } else { clamp(bx + i, 0, w - 1) })]; }
    }
    if loop_filter {
        let limit = FILTER_LIMITS[quant] as i64;
        if quot(vx, 1 << sh) & 7 != 0 { smooth_edge(2 + 8 - (sx & 7), 1, 16, limit); }
        if quot(vy, 1 << sh) & 7 != 0 { smooth_edge((2 + 8 - (sy & 7)) * 16, 16, 1, limit); }
    }
    let d0 = dst + y * w + x;
    if mx == 0 && my == 0 { for j in 8 { for i in 8 { planes[d0 + j * w + i] = bl[34 + j * 16 + i] as! u8; } } return; }
    var cubic = luma && bicubic;
    if luma && profile == 3 {
        if !auto_pm { cubic = true; }
        else {
            let lim = 1 << (mv_limit + 1);
            if abs(vx) <= lim && abs(vy) <= lim {
                let o = 34 + (if vx < 0 { 1 } else { 0 }) + (if vy < 0 { 16 } else { 0 });
                var sum = 0; var sq = 0;
                for j in 4 { for i in 4 { let q = bl[o + j * 32 + i * 2]; sum += q; sq += q * q; } }
                if ((sq * 16 - sum * sum) >> 8 & 0xFFFF) >= var_limit { cubic = true; }
            }
        }
    }
    if !cubic {
        for j in 9 { for i in 8 { let o = 34 + j * 16 + i; half[j * 16 + i] = (bl[o] * (8 - mx) + bl[o + 1] * mx + 4) >> 3; } }
        for j in 8 { for i in 8 { let o = j * 16 + i; planes[d0 + j * w + i] = ((half[o] * (8 - my) + half[o + 16] * my + 4) >> 3) as! u8; } }
        return;
    }
    let ch = (alpha_filter * 8 + mx) * 4; let cv = (alpha_filter * 8 + my) * 4;
    for j in 11 { for i in 8 {
        let o = 18 + j * 16 + i;
        half[j * 16 + i] = if mx == 0 { bl[o] } else { clamp((bl[o - 1] * BICUBIC[ch] + bl[o] * BICUBIC[ch + 1] + bl[o + 1] * BICUBIC[ch + 2] + bl[o + 2] * BICUBIC[ch + 3] + 64) >> 7, 0, 255) };
    } }
    for j in 8 { for i in 8 {
        let o = 16 + j * 16 + i;
        planes[d0 + j * w + i] = (if my == 0 { half[o] } else { clamp((half[o - 16] * BICUBIC[cv] + half[o] * BICUBIC[cv + 1] + half[o + 16] * BICUBIC[cv + 2] + half[o + 32] * BICUBIC[cv + 3] + 64) >> 7, 0, 255) }) as! u8;
    } }
}

// ---- macroblocks -------------------------------------------------------------------------------------------

// Types in the order of their probabilities.
let T_SAME = 0; let T_INTRA = 1; let T_MOVED = 2; let T_NEAREST = 3; let T_NEAR = 4; let T_GSAME = 5; let T_GMOVED = 6; let T_FOUR = 7; let T_GNEAREST = 8; let T_GNEAR = 9;
struct MB { ref: u8, x: i16, y: i16 }
var mbs: MB[>..];
fn ref_of(t: i64) -> i64 { if t == T_INTRA { 0 } else if t == T_GSAME || t == T_GMOVED || t >= T_GNEAREST { 2 } else { 1 } }
const NEARBY: i64[24] = [0, -1, -1, 0, -1, -1, 1, -1, 0, -2, -2, 0, -2, -1, -1, -2, 1, -2, 2, -1, -2, -2, 2, -2];
var cand: i64[7] = [0; 7];                     // count, then nearest, near and predicted vectors
fn candidates(s: Film&, mx: i64, my: i64, ref: i64) {
    for &c in cand { c = 0; }
    for i in 12 {
        let x = mx + NEARBY[i * 2]; let y = my + NEARBY[i * 2 + 1];
        if x < 0 || y < 0 || x >= s.mw { continue; }
        let q = mbs[y * s.mw + x];
        if q.ref != ref || q.x == 0 && q.y == 0 { continue; }
        if cand[0] == 0 { cand[0] = 1; cand[1] = q.x; cand[2] = q.y; if i < 2 { cand[5] = q.x; cand[6] = q.y; } }
        else if q.x != cand[1] || q.y != cand[2] { cand[0] = 2; cand[3] = q.x; cand[4] = q.y; break; }
    }
}
fn read_mv(c: i64) -> i64 {
    var v = 0;
    if !bit(0, md[mo + M_NZ + c]) {
        let t = mo + M_TREE + c * 7;
        v = if !bit(0, md[t]) { if !bit(0, md[t + 1]) { if bit(0, md[t + 2]) { 1 } else { 0 } } else if bit(0, md[t + 3]) { 3 } else { 2 } }
            else if !bit(0, md[t + 4]) { if bit(0, md[t + 5]) { 5 } else { 4 } } else if bit(0, md[t + 6]) { 7 } else { 6 };
    } else {
        let r = mo + M_RAW + c * 8;
        for o in LONG_ORDER { if bit(0, md[r + o]) { v |= 1 << o; } }
        if v & 0xF0 != 0 { if bit(0, md[r + 3]) { v |= 8; } } else { v |= 8; }
    }
    if v != 0 && bit(0, md[mo + M_SIGN + c]) { -v } else { v }
}
var dc_top: i64[>..]; var ref_top: u8[>..];    // luma columns, then u, then v
var dc_left: i64[4] = [0; 4]; var ref_left: u8 = 42;
var dc_last: i64[9] = [0; 9];

fn decode_layer(s: Film&, pic: i64, off: i64, end: i64, alpha: bool) -> bool {
    let k = if multi { 1 } else { 0 };
    if multi { if huff { } else { ar_open(1, off + part2, end); } }
    if is_intra { reset_models(); } else { if !mode_models() { return false; } mv_models(); }
    coef_models();
    if huff {
        for i in 2 { htoken_tree(i, mo + M_DC + i * 11); hrun_tree(26 + i, mo + M_RUN + i * 14); }
        for p in 2 { for m in 3 { for b in 4 { htoken_tree(2 + (p * 3 + m) * 4 + b, mo + M_AC + m * 132 + p * 66 + b * 11); } } }
        if multi { vp = off + part2; vbit = 0; vend = end; vfail = false; }
    }
    var lace_p = if laced { bits(0, 8) } else { 0 };
    var laced_mb = false;
    dc_q = DC_QUANTS[quant] as i64 * 4; ac_q = AC_QUANTS[quant] as i64 * 4;
    let cw = s.mw * 2;
    top_ctx.clear(); top_ctx.resize(cw * 2, 0);
    dc_top.clear(); dc_top.resize(cw * 2, 0);
    ref_top.clear(); ref_top.resize(cw * 2, 42);
    for &v in dc_last { v = 0; }
    dc_last[1] = 128; dc_last[2] = 128;
    for i in 2 { dc_run[i] = 0; ac_run[i] = 0; }
    if is_intra { mbs.clear(); }
    if mbs.len != s.mw * s.mh { mbs.clear(); mbs.resize(s.mw * s.mh, MB { 0, 0, 0 }); }
    var kind = T_SAME;
    let w = s.mw * 16; let h = s.mh * 16;
    let gold = if alpha { s.gold_a } else { s.gold };
    let main = if alpha { 3 } else { 0 };
    for my in s.mh {
        ref_left = 42;
        for &v in dc_left { v = 0; } for &v in left_ctx { v = 0; }
        for mx in s.mw {
            if laced {
                let p = if mx == 0 { lace_p } else if !laced_mb { lace_p + (256 - lace_p >> 1) } else { lace_p - (lace_p >> 1) };
                laced_mb = bit(0, p);
            }
            let at_ = my * s.mw + mx;
            if is_intra { kind = T_INTRA; mbs[at_] = MB { 0, 0, 0 }; }
            else {
                candidates(s, mx, my, 1);
                let o = mo + M_MODE + ((cand[0] + 1) % 3 * 10 + kind) * 10;
                if !bit(0, md[o + 9]) {
                    kind = if !bit(0, md[o]) { if !bit(0, md[o + 1]) { if bit(0, md[o + 3]) { T_MOVED } else { T_SAME } } else if bit(0, md[o + 4]) { T_NEAR } else { T_NEAREST } }
                           else if !bit(0, md[o + 2]) { if bit(0, md[o + 5]) { T_FOUR } else { T_INTRA } }
                           else if !bit(0, md[o + 6]) { if bit(0, md[o + 7]) { T_GMOVED } else { T_GSAME } } else if bit(0, md[o + 8]) { T_GNEAR } else { T_GNEAREST };
                }
                let ref = ref_of(kind);
                if ref == 2 { candidates(s, mx, my, 2); }
                let src = if ref == 2 { gold } else { s.cur };
                var x = 0; var y = 0;
                if kind == T_FOUR {
                    var sub: i64[4] = [0; 4];
                    for b in 4 { sub[b] = bits(0, 2); }
                    var tx = 0; var ty = 0;
                    for b in 4 {
                        x = 0; y = 0;
                        match sub[b] { 1 => { x = cand[5] + read_mv(0); y = cand[6] + read_mv(1); }, 2 => { x = cand[1]; y = cand[2]; }, 3 => { x = cand[3]; y = cand[4]; }, _ => {}, }
                        tx += x; ty += y;
                        predict(plane(s, src, main), plane(s, pic, main), w, h, mx * 16 + (b & 1) * 8, my * 16 + (b & 2) * 4, x, y, true);
                    }
                    mbs[at_] = MB { 1, x as! i16, y as! i16 };
                    if !alpha {
                        let cx = (tx + (if tx >= 0 { 2 } else { 1 })) >> 2; let cy = (ty + (if ty >= 0 { 2 } else { 1 })) >> 2;
                        for p in 1..3 { predict(plane(s, src, p), plane(s, pic, p), w / 2, h / 2, mx * 8, my * 8, cx, cy, false); }
                    }
                } else {
                    match kind {
                        T_MOVED, T_GMOVED => { x = cand[5] + read_mv(0); y = cand[6] + read_mv(1); },
                        T_NEAREST, T_GNEAREST => { x = cand[1]; y = cand[2]; }, T_NEAR, T_GNEAR => { x = cand[3]; y = cand[4]; }, _ => {},
                    }
                    mbs[at_] = MB { ref as! u8, x as! i16, y as! i16 };
                    if ref > 0 {
                        for b in 4 { predict(plane(s, src, main), plane(s, pic, main), w, h, mx * 16 + (b & 1) * 8, my * 16 + (b & 2) * 4, x, y, true); }
                        if !alpha { for p in 1..3 { predict(plane(s, src, p), plane(s, pic, p), w / 2, h / 2, mx * 8, my * 8, x, y, false); } }
                    }
                }
            }
            let ref = ref_of(kind);
            for b in 6 {
                for &c in co { c = 0; }
                let p = max(0, b - 3);
                let ctx = if b < 4 { b >> 1 } else { b - 2 };
                let col = if b < 4 { mx * 2 + (b & 1) } else { cw + (p - 1) * s.mw + mx };
                if huff { if !hcoefs(if b < 4 { 0 } else { 1 }) { return false; } } else if !coefs(k, if b < 4 { 0 } else { 1 }, ctx, col) { return false; }
                // The DC level builds on the neighbours made from the same reference.
                var dc = 0; var n = 0;
                if b < 4 && b & 1 == 1 || ref_left == ref { dc += dc_left[ctx]; n++; }
                if ref_top[col] == ref { dc += dc_top[col]; n++; }
                if n == 0 { dc = dc_last[ref * 3 + p]; } else if n == 2 { dc = quot(dc, 2); }
                dc += co[0];
                ref_top[col] = ref as! u8;
                dc_top[col] = dc; dc_left[ctx] = dc; dc_last[ref * 3 + p] = dc;
                co[0] = ((dc * dc_q) as! i16) as i64;
                if b < 4 {
                    let lace = laced_mb;
                    put_coefs(plane(s, pic, main) + (my * 16 + (if lace { b >> 1 } else { (b >> 1) * 8 })) * w + mx * 16 + (b & 1) * 8, if lace { w * 2 } else { w }, ref == 0);
                } else if !alpha { put_coefs(plane(s, pic, p) + my * 8 * (w / 2) + mx * 8, w / 2, ref == 0); }
            }
            ref_left = ref as! u8;
        }
    }
    true
}

fn decode_vp6(k: i64, off0: i64, end0: i64, alpha: bool) -> bool {
    var off = off0; var end = end0;
    let s .= films[k];
    if s.model < 0 { s.model = md.len; md.resize(md.len + MODEL * 2, 0); s.off = -1; s.alpha = alpha; }
    if end - off < 8 { return false; }
    if alpha { off += 3; end = off + ((D[off - 3] as i64) << 16 | (D[off - 2] as i64) << 8 | D[off - 1]); if end >= end0 { return false; } }
    mo = s.model;
    if D[off] & 128 != 0 && (s.off < 0 || s.cur < 0) { return false; }
    if !header(s, off, end) { return false; }
    var pic = 0;
    while pic == s.cur || pic == s.gold || pic == s.gold_a { pic++; }
    if !decode_layer(s, pic, off, end, false) { return false; }
    let g = is_gold;
    if alpha {
        let intra = is_intra;
        mo = s.model + MODEL;
        if !header(s, end, end0) || is_intra != intra { return false; }
        let keep: MB[] = copy(mbs);
        if !decode_layer(s, pic, end, end0, true) { return false; }
        mbs.clear(); mbs.append(keep);
        if is_gold { s.gold_a = pic; }
    }
    if g { s.gold = pic; }
    s.cur = pic;
    to_bitmap(s, pic);
    true
}
