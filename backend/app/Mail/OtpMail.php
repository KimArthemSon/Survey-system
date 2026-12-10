<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Queue\SerializesModels;

class OtpMail extends Mailable
{
    use Queueable, SerializesModels;

    public $otp;
    public $purpose;

    public function __construct($otp, $purpose)
    {
        $this->otp = $otp;
        $this->purpose = $purpose;
    }

    public function build()
    {
        $subject = $this->purpose === 'registration' ? 'Verify Your Email Address' : 'Password Reset Code';
        
        // Render the new blue-themed blade view
        return $this->subject($subject)
                    ->view('emails.otp');
    }
}