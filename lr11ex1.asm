.386
.model flat, stdcall
option casemap:none

; --- LIBRARY INCLUSIONS ---
includelib kernel32.lib
includelib user32.lib

; These libraries are required for C functions (like sprintf) in modern VS versions
includelib msvcrt.lib
includelib legacy_stdio_definitions.lib
includelib ucrt.lib      
includelib vcruntime.lib 

; --- FUNCTION PROTOTYPES ---
ExitProcess PROTO :DWORD
MessageBoxA PROTO :DWORD, :DWORD, :DWORD, :DWORD
sprintf     PROTO C :VARARG 

.data
    ; --- Input variables (double precision / REAL8) ---
    val_a   REAL8 10.0
    val_b   REAL8 2.0
    val_c   REAL8 6.0
    val_d   REAL8 -2.0

    ; --- Constants ---
    c32     REAL8 32.0
    c2      REAL8 2.0
    c9      REAL8 9.0
    
    ; --- Output variables ---
    res     REAL8 ?                 ; Variable to store the final result
    szFmt   db "Result X = %.4f", 0 ; Format string for sprintf
    buffer  db 128 dup(?)           ; Buffer for the output text
    caption db "Lab FPU Result", 0  ; MessageBox title

.code
main proc
    finit                   ; Initialize FPU

    ; ==========================================================
    ; PART 1: Calculate denominator term -> 1 / (32 * d^4)
    ; ==========================================================
    fld val_d               ; Load d (-2.0) onto FPU stack. ST(0) = -2.0
    fmul st(0), st(0)       ; d^2 = 4.0
    fmul st(0), st(0)       ; d^4 = 16.0
    fmul c32                ; 32 * d^4 = 512.0
    
    fld1                    ; Load 1.0. Stack: ST(0)=1.0, ST(1)=512.0
    fdivrp                  ; Divide 1.0 / 512.0. 
                            ; Result is Term1 (approx 0.00195). ST(0) holds this value.

    ; ==========================================================
    ; PART 2: Calculate expression inside parentheses
    ; Formula: (a/b - 2c^2/d^3 + 9b)
    ; ==========================================================
    
    ; Step A: Calculate a / b
    fld val_a               ; Load a
    fdiv val_b              ; a / b = 5.0. Stack: 5.0, Term1

    ; Step B: Calculate 2c^2 / d^3
    fld val_c               ; Load c
    fmul st(0), st(0)       ; c^2 = 36.0
    fmul c2                 ; 2 * c^2 = 72.0. Stack: 72.0, 5.0, Term1
    
    fld val_d               ; Load d
    fld st(0)               ; Duplicate d on stack
    fmul st(0), st(1)       ; d^2 = 4.0
    fmul                    ; d^3 = -8.0. Stack: -8.0, 72.0, 5.0, Term1
    
    fdivp st(1), st(0)      ; Divide 72.0 / -8.0 = -9.0. Stack: -9.0, 5.0, Term1
    
    ; Step C: Subtract (Step A - Step B)
    ; Current Stack: ST(0)=-9.0, ST(1)=5.0
    fsubp st(1), st(0)      ; 5.0 - (-9.0) = 14.0. Stack: 14.0, Term1

    ; Step D: Add 9b
    fld val_b               ; Load b (2.0)
    fmul c9                 ; 9 * b = 18.0. Stack: 18.0, 14.0, Term1
    faddp st(1), st(0)      ; 14.0 + 18.0 = 32.0. Stack: 32.0, Term1

    ; ==========================================================
    ; PART 3: Final Calculation
    ; Formula: Term1 * (Parentheses Result)^2
    ; ==========================================================
    
    fmul st(0), st(0)       ; Square the parentheses result (32.0^2 = 1024.0)
    fmul                    ; Multiply by Term1 (1024.0 * 1/512.0)
    
    fstp res                ; Store result in variable 'res' and pop stack

    ; ==========================================================
    ; PART 4: Convert to string and Output
    ; ==========================================================
    
    ; Prepare stack for sprintf (C Calling Convention: arguments pushed right-to-left)
    ; sprintf(buffer, format, double_val)
    
    sub esp, 8              ; Reserve space for double
    fld res                 ; Load result back to FPU to push it to CPU stack
    fstp qword ptr [esp]    ; Store 8 bytes (double) at stack pointer
    
    push offset szFmt       ; Push address of format string
    push offset buffer      ; Push address of buffer
    call sprintf            ; Call C runtime function
    add esp, 16             ; Clean up stack (8 bytes for double + 4 + 4)

    ; Display MessageBox
    push 0                  ; MB_OK parameter
    push offset caption     ; Title of the window
    push offset buffer      ; Text content
    push 0                  ; Handle to owner window (NULL)
    call MessageBoxA

    push 0
    call ExitProcess
main endp
end main